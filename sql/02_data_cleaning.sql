-- 02 | Keep qualifying positive transactions, then remove exact duplicates.
-- Run in a fresh dedicated schema using Run_Upgrade.sql (no destructive drops).
-- Sales value includes positive operational charges; it is not net revenue or profit.
-- Workflow: raw_retail -> clean_sales -> final_sales.
-- A sale qualifies only when quantity and price are positive and the invoice is not a cancellation.
-- Calculate quantity * price once per transaction line so later queries reuse one definition.
-- Keep missing customer IDs here; customer-specific analyses filter them separately.
CREATE TABLE clean_sales AS
SELECT invoice, stock_code, description, quantity, invoice_date, price, customer_id, country,
       (quantity * price)::numeric(18,4) AS revenue
FROM raw_retail
WHERE quantity > 0 AND price > 0 AND invoice NOT LIKE 'C%';

-- ROW_NUMBER is safe without a tie-breaker because every partition contains
-- identical transaction lines. rn is retained for workbook compatibility.
-- ROW_NUMBER assigns a number to each copy of the same complete transaction line.
-- Keeping rn = 1 preserves one copy without removing other legitimate products on the invoice.
-- The raw source has no unique line ID; two genuinely identical purchases cannot be distinguished,
-- so treating exact matches as duplicates is a documented analytical assumption.
-- 1,041,670 qualifying lines reduce to 1,007,913 after this step. The excluded duplicates
-- represent GBP 496,334.12 of recorded positive sales value, not a measured cash saving.
CREATE TABLE final_sales AS
SELECT *
FROM (
    SELECT *, ROW_NUMBER() OVER (
        PARTITION BY invoice, stock_code, description, quantity, invoice_date, price, customer_id, country
    ) AS rn
    FROM clean_sales
) AS numbered
WHERE rn = 1;

-- These indexes support recurring date, customer and product lookups.
-- ANALYZE gathers PostgreSQL planner statistics; it does not change the records.
CREATE INDEX ON final_sales (invoice_date);
CREATE INDEX ON final_sales (customer_id);
CREATE INDEX ON final_sales (stock_code);
ANALYZE final_sales;

-- The last observed day is not a complete December 2011.
-- Store the boundaries once instead of repeating date calculations in every query.
-- The snapshot is the day after the latest sale (10 Dec 2011), providing a common
-- reference date for all customers' recency and for the full-month reporting rules.
CREATE TABLE analysis_period AS
SELECT MIN(invoice_date)::date AS first_date, MAX(invoice_date)::date AS last_date,
       MAX(invoice_date)::date + 1 AS snapshot_date
FROM final_sales;

-- Reconcile the row counts and the value before/after deduplication.
-- The final benchmark is GBP 20,476,260.45. There are 228,488 qualifying clean lines
-- without a customer ID; their GBP 3,101,456.18 sales value remains in the overall KPIs.
-- The full validation suite in step 05 checks these benchmarks and data integrity.
SELECT (SELECT COUNT(*) FROM raw_retail) AS raw_rows,
       (SELECT COUNT(*) FROM clean_sales) AS qualifying_rows,
       COUNT(*) AS final_rows,
       (SELECT COUNT(*) FROM clean_sales) - COUNT(*) AS removed_exact_duplicates,
       ROUND((SELECT SUM(revenue) FROM clean_sales) - SUM(revenue), 2) AS removed_duplicate_value,
       ROUND(SUM(revenue), 2) AS qualifying_sales_value,
       COUNT(*) FILTER (WHERE customer_id IS NULL) AS unidentified_lines,
       ROUND(SUM(revenue) FILTER (WHERE customer_id IS NULL), 2) AS unidentified_sales_value
FROM final_sales;
