-- 01 | Understand the source before cleaning.
-- raw_retail is the imported Online Retail II data (one transaction line).
-- The upgrade runner exposes public.raw_retail through a read-only-use view
-- in a fresh candidate schema; it never imports, truncates or updates it.

-- Start with row count and date coverage to understand the scale and observation window.
-- COUNT(DISTINCT ...) counts unique invoices and known customers, not individual lines.
-- The source has 1,067,371 lines from 1 Dec 2009 to 9 Dec 2011.
-- The last month is incomplete, so later monthly comparisons must handle that boundary.
SELECT COUNT(*) AS raw_rows, MIN(invoice_date) AS first_observed,
       MAX(invoice_date) AS last_observed,
       COUNT(DISTINCT invoice) AS invoices,
       COUNT(DISTINCT customer_id) AS identified_customers
FROM raw_retail;

-- Missing customer IDs do not invalidate otherwise eligible sales.
-- Check completeness before choosing a cleaning rule. Missing descriptions affect labels;
-- missing customer IDs affect the ability to attribute sales to a person.
-- Observed: 243,007 raw lines lack a customer ID and 4,382 lack a description.
-- Dropping every such row would lose sales information, so missing customer IDs stay in sales
-- analysis when the transaction otherwise qualifies; they are excluded from customer metrics.
SELECT COUNT(*) FILTER (WHERE invoice IS NULL OR BTRIM(invoice) = '') AS missing_invoice,
       COUNT(*) FILTER (WHERE stock_code IS NULL OR BTRIM(stock_code) = '') AS missing_code,
       COUNT(*) FILTER (WHERE description IS NULL) AS missing_description,
       COUNT(*) FILTER (WHERE invoice_date IS NULL) AS missing_date,
       COUNT(*) FILTER (WHERE quantity IS NULL) AS missing_quantity,
       COUNT(*) FILTER (WHERE price IS NULL) AS missing_price,
       COUNT(*) FILTER (WHERE customer_id IS NULL) AS missing_customer,
       COUNT(*) FILTER (WHERE country IS NULL OR BTRIM(country) = '') AS missing_country
FROM raw_retail;

-- Mutually exclusive categories; reversal value is NOT a verified refund total.
-- CASE evaluates the first matching condition, so each line belongs to one category.
-- The audit found 1,041,670 eligible positive lines, 19,494 cancellation-invoice lines,
-- 3,457 other negative-quantity lines and 2,750 non-positive-price lines.
-- These findings support the explicit positive-sales filter in step 02.
-- They do not establish which entries are actual cash refunds or the retailer's net revenue.
WITH classified AS (
    SELECT *, CASE
        WHEN invoice LIKE 'C%' THEN 'Cancellation invoice'
        WHEN quantity < 0 THEN 'Other negative quantity'
        WHEN quantity = 0 THEN 'Zero quantity'
        WHEN price <= 0 THEN 'Non-positive price'
        WHEN quantity > 0 AND price > 0 AND invoice NOT LIKE 'C%' THEN 'Eligible positive line'
        ELSE 'Missing required field'
    END AS line_type FROM raw_retail
)
SELECT line_type, COUNT(*) AS lines, ROUND(SUM(quantity * price), 2) AS signed_value
FROM classified GROUP BY line_type ORDER BY lines DESC;

-- This separate diagnostic measures recorded reversal activity. It may overlap the
-- cancellation category above, so do not add its line count to the classified totals.
-- Signed reversal amounts describe the transactions, not confirmed customer refunds.
SELECT COUNT(*) AS negative_quantity_positive_price_lines,
       ROUND(SUM(-quantity * price), 2) AS recorded_reversal_value
FROM raw_retail WHERE quantity < 0 AND price > 0;

-- Exact-match duplicates are treated as repeated records for this project.
-- Without a unique line ID, identical genuine purchases cannot be ruled out.
-- GROUP BY uses all eight source fields: same invoice alone is not a duplicate,
-- because an order may contain several products. NULL customer IDs group together.
-- The raw audit found 34,335 extra exact-match rows. We remove duplicates only after
-- applying the positive-sales filter, where the number of extra rows is 33,757.
WITH duplicates AS (
    SELECT COUNT(*) AS copies
    FROM raw_retail
    GROUP BY invoice, stock_code, description, quantity, invoice_date, price, customer_id, country
    HAVING COUNT(*) > 1
)
SELECT COUNT(*) AS duplicate_groups, COALESCE(SUM(copies - 1), 0) AS extra_rows
FROM duplicates;

-- Some stock codes have several descriptions (for example, 22423 has seven distinct
-- non-NULL descriptions in the raw data). Grouping products by description could split
-- one product into multiple rankings. Use stock_code as the identifier and choose a
-- consistent description for display in step 03.
SELECT stock_code, COUNT(DISTINCT description) AS distinct_descriptions
FROM raw_retail GROUP BY stock_code HAVING COUNT(DISTINCT description) > 1
ORDER BY distinct_descriptions DESC, stock_code LIMIT 20;
