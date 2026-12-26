-- 03 | Business analysis and sales dashboard data.
-- Product identity is stock_code; use its most frequent observed description.
-- Alphabetical order resolves equal description frequencies deterministically.

-- Choose a consistent display label for each stock code using observed frequency.
-- This prevents different spellings from fragmenting a single product's total.
-- A primary key guarantees one lookup row per stock code. Operational codes and
-- gift-related codes are identified by the project rules so they do not distort
-- merchandise rankings; their eligible values still count towards headline sales.
CREATE TABLE product_dimension AS
WITH description_counts AS (
    SELECT stock_code, description, COUNT(*) AS line_count
    FROM final_sales GROUP BY stock_code, description
), ranked AS (
    SELECT *, ROW_NUMBER() OVER (
        PARTITION BY stock_code ORDER BY line_count DESC, description COLLATE "C" ASC NULLS LAST
    ) AS label_rank
    FROM description_counts
)
SELECT stock_code, COALESCE(description, stock_code) AS product_description,
       -- Explicit operational codes checked against source descriptions.
       NOT (UPPER(stock_code) IN ('M','DOT','POST','AMAZONFEE','C2','B','ADJUST','ADJUST2',
            'BANK CHARGES','D','S','TEST001','TEST002')
            OR LEFT(UPPER(stock_code), 5) = 'GIFT_') AS is_merchandise
FROM ranked WHERE label_rank = 1;
ALTER TABLE product_dimension ADD PRIMARY KEY (stock_code);

-- One-to-one product lookup keeps the original transaction-line grain.
-- The flag affects merchandise rankings only, not headline sales KPIs.
-- Keep one row per qualifying sales line. Joining a one-row-per-product lookup
-- The reporting month comes from invoice_date; the complete-month flag excludes
-- incomplete edge months from the trend while leaving all sales available for KPIs.
-- Tableau uses this reporting view for its sales dashboard.
CREATE VIEW vw_sales_reporting AS
SELECT f.*, p.product_description,
       f.stock_code || ' | ' || p.product_description AS product_label,
       p.is_merchandise,
       DATE_TRUNC('month', f.invoice_date)::date AS sales_month,
       (DATE_TRUNC('month', f.invoice_date)::date >= a.first_date
         AND (DATE_TRUNC('month', f.invoice_date) + INTERVAL '1 month' - INTERVAL '1 day')::date <= a.last_date)
         AS is_full_calendar_month
FROM final_sales f
JOIN product_dimension p USING (stock_code)
CROSS JOIN analysis_period a;

-- 1. All observed dates, including partial December 2011.
-- Sum line-level sales but count distinct invoices for orders and distinct known IDs
-- for customers. Using COUNT(*) for orders would count product lines instead.
-- AOV = total qualifying sales / distinct orders. NULLIF avoids division by zero.
-- Benchmarks: GBP 20.48M, 40,077 orders, 5,878 identified customers, GBP 510.92 AOV.
-- 15.15% of qualifying sales lack a known customer ID; retain those sales in the total.
SELECT ROUND(SUM(revenue),2) AS qualifying_sales_value,
       COUNT(DISTINCT invoice) AS orders,
       COUNT(DISTINCT customer_id) AS identified_customers,
       ROUND(SUM(revenue) / NULLIF(COUNT(DISTINCT invoice),0),2) AS avg_order_value,
       ROUND(100.0 * SUM(revenue) FILTER (WHERE customer_id IS NULL) / NULLIF(SUM(revenue),0),2)
           AS unidentified_sales_pct
FROM final_sales;

-- 2. Monthly trend. Keep the incomplete month visible in the data, but use
-- is_full_calendar_month = true for comparable monthly trend visuals.
-- The complete calendar-month series runs from December 2009 to November 2011.
-- December 2011 contains GBP 637,808.33 across only part of the month, not a full month.
-- Including it in a monthly trend would suggest a misleading end-of-series decline.
-- November 2010 and November 2011 are strong months; investigate seasonality rather
-- than assuming a particular promotion caused the pattern.
SELECT sales_month, is_full_calendar_month,
       COUNT(DISTINCT invoice) AS orders, ROUND(SUM(revenue),2) AS sales_value
FROM vw_sales_reporting GROUP BY sales_month, is_full_calendar_month ORDER BY sales_month;

-- Equivalent dates: January-November in each of the two complete comparison years.
-- Compare Jan-Nov 2010 and Jan-Nov 2011 so both periods cover the same months.
-- LAG retrieves the previous year's measure, allowing growth = (current/prior - 1)*100.
-- Finding: sales rose 1.90%, orders fell 4.63%, and AOV rose 6.84%.
-- Examine price, product mix and order size; the query does not establish causality.
WITH annual AS (
    SELECT EXTRACT(YEAR FROM invoice_date)::int AS sales_year, SUM(revenue) AS sales_value,
           COUNT(DISTINCT invoice) AS orders,
           SUM(revenue) / NULLIF(COUNT(DISTINCT invoice),0) AS aov
    FROM final_sales
    WHERE (invoice_date >= DATE '2010-01-01' AND invoice_date < DATE '2010-12-01')
       OR (invoice_date >= DATE '2011-01-01' AND invoice_date < DATE '2011-12-01')
    GROUP BY 1
)
SELECT sales_year, ROUND(sales_value,2) AS sales_value, orders, ROUND(aov,2) AS aov,
       ROUND(100.0*(sales_value / NULLIF(LAG(sales_value) OVER (ORDER BY sales_year),0)-1),2) AS sales_growth_pct,
       ROUND(100.0*(orders::numeric / NULLIF(LAG(orders) OVER (ORDER BY sales_year),0)-1),2) AS order_growth_pct,
       ROUND(100.0*(aov / NULLIF(LAG(aov) OVER (ORDER BY sales_year),0)-1),2) AS aov_growth_pct
FROM annual ORDER BY sales_year;

-- 3. Geographic contribution.
-- Rank countries by qualifying sales. The window sum provides the total across
-- the grouped country results, used as the denominator for percentage contribution.
-- The UK contributes GBP 17.41M (85.03%); this motivates tracking domestic performance
-- and examining international markets separately rather than ranking them by size alone.
SELECT country, COUNT(DISTINCT invoice) AS orders, ROUND(SUM(revenue),2) AS sales_value,
       ROUND(100.0 * SUM(revenue) / NULLIF(SUM(SUM(revenue)) OVER (),0),2) AS sales_share_pct
FROM final_sales GROUP BY country ORDER BY sales_value DESC, country;

-- 4. Merchandise rankings. Weighted unit price = sales value / units.
-- Build one record per merchandise product. Weighted unit price is sales / units
-- (not the simple average of invoice-line prices), so larger quantities contribute appropriately.
CREATE VIEW vw_product_performance AS
SELECT stock_code, product_description, SUM(quantity) AS units,
       SUM(revenue) AS sales_value,
       SUM(revenue) / NULLIF(SUM(quantity),0) AS weighted_unit_price
FROM vw_sales_reporting WHERE is_merchandise
GROUP BY stock_code, product_description;

-- Rank by money first to identify the largest sales contributors. Stock code 22423
-- (Regency Cakestand 3 Tier) leads with GBP 330,590.32.
SELECT stock_code, product_description, units, ROUND(sales_value,2) AS sales_value,
       ROUND(weighted_unit_price,2) AS weighted_unit_price
FROM vw_product_performance ORDER BY sales_value DESC, stock_code LIMIT 10;
-- Then rank by quantity: high unit volume does not necessarily mean high sales value.
-- Stock code 84077 leads in units (106,139) but records GBP 24,445.61 in sales.
-- Review both measures before drawing conclusions about the product assortment.
SELECT stock_code, product_description, units, ROUND(sales_value,2) AS sales_value
FROM vw_product_performance ORDER BY units DESC, stock_code LIMIT 10;

-- 5. Identified-customer purchase behaviour (all observed dates).
-- Aggregate by identifiable customer using distinct invoices; this creates the customer
-- grain needed to compare purchase frequency and historical value.
-- Repeat = more than one qualifying order in the observed period, not a prediction of loyalty.
CREATE VIEW vw_customer_performance AS
SELECT customer_id, COUNT(DISTINCT invoice) AS orders, SUM(revenue) AS sales_value,
       SUM(revenue)/NULLIF(COUNT(DISTINCT invoice),0) AS avg_order_value
FROM final_sales WHERE customer_id IS NOT NULL GROUP BY customer_id;

SELECT customer_id, orders, ROUND(sales_value,2) AS sales_value, ROUND(avg_order_value,2) AS aov
FROM vw_customer_performance ORDER BY sales_value DESC, customer_id LIMIT 10;
-- 4,255 identified customers purchased more than once (72.39%); 1,623 purchased once.
-- This suggests testing a second-purchase campaign, not assuming it will improve retention.
SELECT CASE WHEN orders > 1 THEN 'Repeat' ELSE 'One-time' END AS customer_type,
       COUNT(*) AS customers, ROUND(SUM(sales_value),2) AS sales_value,
       ROUND(100.0 * COUNT(*) / NULLIF(SUM(COUNT(*)) OVER (),0),2) AS customer_share_pct
FROM vw_customer_performance GROUP BY 1 ORDER BY 1;

-- 6. Top 10 identified customers' share of identified sales only.
-- Measure concentration within known customers only. The top 10 represent 16.04%
-- of identified-customer sales. Do not use the entire sales total as the denominator
-- because some transaction lines cannot be assigned to an individual customer.
WITH top_ten AS (
    SELECT sales_value FROM vw_customer_performance ORDER BY sales_value DESC, customer_id LIMIT 10
)
SELECT ROUND((SELECT SUM(sales_value) FROM top_ten),2) AS top_10_sales,
       ROUND(SUM(sales_value),2) AS identified_sales,
       ROUND(100.0 * (SELECT SUM(sales_value) FROM top_ten) / NULLIF(SUM(sales_value),0),2) AS top_10_share_pct
FROM vw_customer_performance;
