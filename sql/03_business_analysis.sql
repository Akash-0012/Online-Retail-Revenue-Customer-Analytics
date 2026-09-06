-- 03_business_analysis.sql
-- answering the actual business questions using final_sales.
-- structure follows the story: overall performance -> trend over time
-- -> where sales come from (geography) -> what sells (products) ->
-- who buys (customers) -> how concentrated the customer base is

-- ------------------------------------------------------------
-- 1. Overall performance
-- ------------------------------------------------------------

SELECT ROUND(SUM(revenue), 2) AS total_revenue
FROM final_sales;

SELECT COUNT(DISTINCT invoice) AS total_orders
FROM final_sales;

SELECT COUNT(DISTINCT customer_id) AS total_customers
FROM final_sales
WHERE customer_id IS NOT NULL;

SELECT ROUND(AVG(order_value), 2) AS avg_order_value
FROM (
    SELECT invoice, SUM(revenue) AS order_value
    FROM final_sales
    GROUP BY invoice
) t;

-- ------------------------------------------------------------
-- 2. Sales trend
-- ------------------------------------------------------------

SELECT DATE_TRUNC('month', invoice_date) AS month,
       COUNT(DISTINCT invoice) AS orders,
       ROUND(SUM(revenue), 2) AS revenue
FROM final_sales
GROUP BY DATE_TRUNC('month', invoice_date)
ORDER BY month;

-- yearly view mainly to see if AOV is moving in a direction, monthly
-- trend above is too noisy for that
SELECT EXTRACT(YEAR FROM invoice_date) AS year,
       COUNT(DISTINCT invoice) AS orders,
       ROUND(SUM(revenue), 2) AS revenue,
       ROUND(SUM(revenue) / COUNT(DISTINCT invoice), 2) AS avg_order_value
FROM final_sales
GROUP BY EXTRACT(YEAR FROM invoice_date)
ORDER BY year;

-- ------------------------------------------------------------
-- 3. Geographic performance
-- ------------------------------------------------------------

SELECT country,
       COUNT(DISTINCT invoice) AS orders,
       ROUND(SUM(revenue), 2) AS revenue,
       ROUND(SUM(revenue) / COUNT(DISTINCT invoice), 2) AS avg_order_value
FROM final_sales
GROUP BY country
ORDER BY revenue DESC
LIMIT 10;

-- ------------------------------------------------------------
-- 4. non-product codes (POST/DOT/M) are excluded here since they represent
-- postage, manual/operational entries, or other non-product activity.
-- otherwise they could distort the product rankings. they are still
-- included in the overall revenue totals; this exclusion is only for
-- product-level analysis.
-- ------------------------------------------------------------

SELECT stock_code,
       description,
       SUM(quantity) AS total_quantity,
       ROUND(AVG(price), 2) AS avg_price,
       ROUND(SUM(revenue), 2) AS revenue
FROM final_sales
WHERE stock_code NOT IN ('M', 'DOT', 'POST')
GROUP BY stock_code, description
ORDER BY revenue DESC
LIMIT 10;

-- checking if the products selling the most units are actually the
-- same ones generating the most revenue, or just cheap stuff sold in bulk
SELECT stock_code,
       description,
       SUM(quantity) AS quantity_sold,
       ROUND(AVG(price), 2) AS avg_price,
       ROUND(SUM(revenue), 2) AS revenue
FROM final_sales
WHERE stock_code NOT IN ('M', 'DOT', 'POST')
GROUP BY stock_code, description
ORDER BY quantity_sold DESC
LIMIT 10;

-- ------------------------------------------------------------
-- 5. Customer performance
-- only customers with an identifiable customer_id are included here.
-- rows without a customer_id remain in final_sales for overall sales
-- analysis but cannot be attributed to an individual customer.
-- ------------------------------------------------------------

SELECT customer_id,
       COUNT(DISTINCT invoice) AS orders,
       ROUND(SUM(revenue), 2) AS revenue,
       ROUND(SUM(revenue) / COUNT(DISTINCT invoice), 2) AS avg_order_value
FROM final_sales
WHERE customer_id IS NOT NULL
GROUP BY customer_id
ORDER BY revenue DESC
LIMIT 10;

SELECT customer_id,
       COUNT(DISTINCT invoice) AS orders
FROM final_sales
WHERE customer_id IS NOT NULL
GROUP BY customer_id
ORDER BY orders DESC
LIMIT 10;

-- a repeat customer = more than one distinct invoice in the period.
-- one-time = exactly one. simple definition, but a defensible one.
SELECT customer_type, COUNT(*) AS customers
FROM (
    SELECT customer_id,
           CASE WHEN COUNT(DISTINCT invoice) > 1 THEN 'Repeat'
                ELSE 'One-time' END AS customer_type
    FROM final_sales
    WHERE customer_id IS NOT NULL
    GROUP BY customer_id
) t
GROUP BY customer_type;

SELECT customer_type,
       ROUND(SUM(revenue), 2) AS revenue
FROM (
    SELECT customer_id,
           CASE WHEN COUNT(DISTINCT invoice) > 1 THEN 'Repeat'
                ELSE 'One-time' END AS customer_type,
           SUM(revenue) AS revenue
    FROM final_sales
    WHERE customer_id IS NOT NULL
    GROUP BY customer_id
) t
GROUP BY customer_type;

-- ------------------------------------------------------------
-- 6. Customer concentration
-- how reliant is the business on a small group of big spenders
-- ------------------------------------------------------------

WITH customer_revenue AS (
    SELECT customer_id, SUM(revenue) AS revenue
    FROM final_sales
    WHERE customer_id IS NOT NULL
    GROUP BY customer_id
),
top_10 AS (
    SELECT SUM(revenue) AS top_10_revenue
    FROM (
        SELECT revenue FROM customer_revenue
        ORDER BY revenue DESC
        LIMIT 10
    ) t
)
SELECT
    ROUND(top_10.top_10_revenue, 2) AS top_10_revenue,
    ROUND(SUM(customer_revenue.revenue), 2) AS total_customer_revenue,
    ROUND(100.0 * top_10.top_10_revenue / SUM(customer_revenue.revenue), 2) AS top_10_pct_of_revenue
FROM customer_revenue
CROSS JOIN top_10
GROUP BY top_10.top_10_revenue;
