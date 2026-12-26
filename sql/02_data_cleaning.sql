-- 02 | Keep qualifying positive transactions, then remove exact duplicates.
-- Run in a fresh dedicated schema using Run_Upgrade.sql (no destructive drops).
-- Sales value includes positive operational charges; it is not net revenue or profit.
CREATE TABLE clean_sales AS
SELECT invoice, stock_code, description, quantity, invoice_date, price, customer_id, country,
       (quantity * price)::numeric(18,4) AS revenue
FROM raw_retail
WHERE quantity > 0 AND price > 0 AND invoice NOT LIKE 'C%';

-- ROW_NUMBER is safe without a tie-breaker because every partition contains
-- identical transaction lines. rn is retained for workbook compatibility.
CREATE TABLE final_sales AS
SELECT *
FROM (
    SELECT *, ROW_NUMBER() OVER (
        PARTITION BY invoice, stock_code, description, quantity, invoice_date, price, customer_id, country
    ) AS rn
    FROM clean_sales
) AS numbered
WHERE rn = 1;

CREATE INDEX ON final_sales (invoice_date);
CREATE INDEX ON final_sales (customer_id);
CREATE INDEX ON final_sales (stock_code);
ANALYZE final_sales;

-- The last observed day is not a complete December 2011.
CREATE TABLE analysis_period AS
SELECT MIN(invoice_date)::date AS first_date, MAX(invoice_date)::date AS last_date,
       MAX(invoice_date)::date + 1 AS snapshot_date
FROM final_sales;

SELECT (SELECT COUNT(*) FROM raw_retail) AS raw_rows,
       (SELECT COUNT(*) FROM clean_sales) AS qualifying_rows,
       COUNT(*) AS final_rows,
       (SELECT COUNT(*) FROM clean_sales) - COUNT(*) AS removed_exact_duplicates,
       ROUND((SELECT SUM(revenue) FROM clean_sales) - SUM(revenue), 2) AS removed_duplicate_value,
       ROUND(SUM(revenue), 2) AS qualifying_sales_value,
       COUNT(*) FILTER (WHERE customer_id IS NULL) AS unidentified_lines,
       ROUND(SUM(revenue) FILTER (WHERE customer_id IS NULL), 2) AS unidentified_sales_value
FROM final_sales;
