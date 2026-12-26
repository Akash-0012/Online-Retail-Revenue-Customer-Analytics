-- 01 | Understand the source before cleaning.
-- raw_retail is the imported Online Retail II data (one transaction line).
-- The upgrade runner exposes public.raw_retail through a read-only-use view
-- in a fresh candidate schema; it never imports, truncates or updates it.

SELECT COUNT(*) AS raw_rows, MIN(invoice_date) AS first_observed,
       MAX(invoice_date) AS last_observed,
       COUNT(DISTINCT invoice) AS invoices,
       COUNT(DISTINCT customer_id) AS identified_customers
FROM raw_retail;

-- Missing customer IDs do not invalidate otherwise eligible sales.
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

SELECT COUNT(*) AS negative_quantity_positive_price_lines,
       ROUND(SUM(-quantity * price), 2) AS recorded_reversal_value
FROM raw_retail WHERE quantity < 0 AND price > 0;

-- Exact-match duplicates are treated as repeated records for this project.
-- Without a unique line ID, identical genuine purchases cannot be ruled out.
WITH duplicates AS (
    SELECT COUNT(*) AS copies
    FROM raw_retail
    GROUP BY invoice, stock_code, description, quantity, invoice_date, price, customer_id, country
    HAVING COUNT(*) > 1
)
SELECT COUNT(*) AS duplicate_groups, COALESCE(SUM(copies - 1), 0) AS extra_rows
FROM duplicates;

SELECT stock_code, COUNT(DISTINCT description) AS distinct_descriptions
FROM raw_retail GROUP BY stock_code HAVING COUNT(DISTINCT description) > 1
ORDER BY distinct_descriptions DESC, stock_code LIMIT 20;
