-- 01_data_exploration.sql
-- first pass at the raw data. just trying to understand what's actually
-- in here before deciding how to clean it in 02. goes roughly in this
-- order: basic shape of the data -> weird invoice/quantity/price cases
-- -> duplicates -> customer id / country gaps -> summary of what I found

SELECT current_database();

CREATE TABLE raw_retail (
       invoice varchar(20),
       stock_code varchar(20),
       description Text,
       quantity INTEGER,
       invoice_date TIMESTAMP,
       price NUMERIC(12,4),
       customer_id VARCHAR(20),
       country varchar(100)
);

SELECT COUNT(*) AS total_rows
FROM raw_retail;

SELECT MIN(invoice_date) AS earliest_date,
       MAX(invoice_date) AS latest_date
FROM raw_retail;

-- missing values across every column in one go
SELECT
    COUNT(*) FILTER (WHERE invoice IS NULL) AS missing_invoice,
    COUNT(*) FILTER (WHERE stock_code IS NULL) AS missing_stock_code,
    COUNT(*) FILTER (WHERE description IS NULL) AS missing_description,
    COUNT(*) FILTER (WHERE quantity IS NULL) AS missing_quantity,
    COUNT(*) FILTER (WHERE invoice_date IS NULL) AS missing_invoice_date,
    COUNT(*) FILTER (WHERE price IS NULL) AS missing_price,
    COUNT(*) FILTER (WHERE customer_id IS NULL) AS missing_customer_id,
    COUNT(*) FILTER (WHERE country IS NULL) AS missing_country
FROM raw_retail;
-- customer_id is missing on a significant share of rows (~22.8%). 
-- these rows are kept for overall sales analysis because the transactions 
-- can still contribute to revenue. customer-level analysis excludes rows 
-- without an identifiable customer_id. revenue coverage is checked separately below.

SELECT COUNT(*) AS negative_quantity_rows
FROM raw_retail
WHERE quantity < 0;

-- invoices starting with C are cancellation transactions in this dataset
SELECT COUNT(*) AS cancelled_rows
FROM raw_retail
WHERE invoice LIKE 'C%';

-- checking how many cancellation rows also have negative quantity
SELECT COUNT(*) FROM raw_retail
WHERE quantity < 0 and invoice LIKE 'C%';

-- checking for cancellation invoices with a positive quantity
SELECT COUNT(*) FROM raw_retail
WHERE quantity > 0 and invoice LIKE 'C%';

SELECT * FROM raw_retail
WHERE quantity > 0 and invoice LIKE 'C%';

-- negative-quantity rows without a C invoice are mostly returns, damages,
-- stock adjustments, or other non-sales activity based on their descriptions
SELECT * FROM raw_retail
WHERE quantity < 0 and invoice NOT LIKE 'C%';

SELECT description,
       COUNT(*) AS row_count
FROM raw_retail
WHERE quantity < 0
  AND invoice NOT LIKE 'C%'
GROUP BY description
ORDER BY row_count DESC;

SELECT COUNT(*) AS zero_price_rows
FROM raw_retail
WHERE quantity < 0
  AND invoice NOT LIKE 'C%'
  AND price = 0;

SELECT COUNT(*) AS zero_price_rows
FROM raw_retail
WHERE quantity > 0
  AND invoice NOT LIKE 'C%'
  AND price = 0;

SELECT description, COUNT(*) AS row_count
FROM raw_retail
WHERE quantity > 0
  AND invoice NOT LIKE 'C%'
  AND price = 0
GROUP BY description
ORDER BY row_count DESC;
-- these positive-quantity rows have no recorded price, so they contribute
-- no revenue. the descriptions also include operational and adjustment entries,
-- so they are excluded from gross sales analysis in 02.

-- checking for exact duplicate transaction rows
SELECT invoice,
       stock_code,
       description,
       quantity,
       invoice_date,
       price,
       customer_id,
       country,
       COUNT(*) AS duplicate_count
FROM raw_retail
GROUP BY invoice,
         stock_code,
         description,
         quantity,
         invoice_date,
         price,
         customer_id,
         country
HAVING COUNT(*) > 1
ORDER BY duplicate_count DESC;
-- NULL customer_id values are grouped together, so exact duplicate
-- rows can still be identified even when customer_id is missing.

-- calculating the extra rows created by duplicate groups
SELECT SUM(duplicate_count - 1) AS extra_duplicate_rows
FROM (
    SELECT COUNT(*) AS duplicate_count
    FROM raw_retail
    GROUP BY invoice,
             stock_code,
             description,
             quantity,
             invoice_date,
             price,
             customer_id,
             country
    HAVING COUNT(*) > 1
) AS duplicates;

SELECT
    COUNT(*) AS total_rows,
    COUNT(customer_id) AS rows_with_customer,
    COUNT(*) - COUNT(customer_id) AS missing_customer_id
FROM raw_retail;

SELECT COUNT(*) AS missing_country
FROM raw_retail
WHERE country IS NULL
   OR TRIM(country) = '';

SELECT
    MIN(quantity) AS min_quantity,
    MAX(quantity) AS max_quantity,
    MIN(price) AS min_price,
    MAX(price) AS max_price
FROM raw_retail;

SELECT COUNT(*) AS negative_price_rows
FROM raw_retail
WHERE price < 0;

-- these negative-price rows are "Adjust bad debt" accounting entries,
-- not product sales, so they are excluded from sales analysis in 02.
SELECT *
FROM raw_retail
WHERE price < 0;

SELECT COUNT(*) AS total_rows,
       COUNT(DISTINCT invoice) AS unique_invoices
FROM raw_retail;

SELECT COUNT(DISTINCT invoice) AS cancelled_invoices
FROM raw_retail
WHERE invoice LIKE 'C%';

SELECT COUNT(DISTINCT invoice) AS normal_invoices
FROM raw_retail
WHERE invoice NOT LIKE 'C%';

SELECT COUNT(DISTINCT customer_id) AS unique_customers
FROM raw_retail
WHERE customer_id IS NOT NULL;

SELECT COUNT(DISTINCT country) AS unique_countries
FROM raw_retail;

SELECT EXTRACT(YEAR FROM invoice_date) AS year,
       COUNT(*) AS transaction_rows
FROM raw_retail
GROUP BY EXTRACT(YEAR FROM invoice_date)
ORDER BY year;

-- preview of the filter that becomes clean_sales in 02
SELECT COUNT(*) AS normal_sales_rows
FROM raw_retail
WHERE quantity > 0
  AND price > 0
  AND invoice NOT LIKE 'C%';

SELECT ROUND(SUM(quantity * price), 2) AS gross_sales_value
FROM raw_retail
WHERE quantity > 0
  AND price > 0
  AND invoice NOT LIKE 'C%';

SELECT COUNT(*) AS return_like_rows
FROM raw_retail
WHERE quantity < 0
  AND price > 0;

-- negative-quantity rows with a positive price represent cancellations,
-- returns, or other reversal activity and are excluded from gross-sales analysis.



-- context check: estimate the value represented by negative-quantity
-- transactions. this includes cancellations, returns, and other reversals,
-- so it is not treated as a direct measure of customer refunds or losses.
SELECT
    ROUND(SUM(ABS(quantity) * price), 2) AS negative_transaction_value,
    (SELECT ROUND(SUM(quantity * price), 2) FROM raw_retail
     WHERE quantity > 0 AND price > 0 AND invoice NOT LIKE 'C%') AS gross_sales_value
FROM raw_retail
WHERE quantity < 0
  AND price > 0;

-- descriptions are not always consistent for the same stock_code,
-- so stock_code is used as the product identifier in product-level analysis.
-- description is retained only as a display label.

-- ------------------------------------------------------------
-- what I'm carrying into 02 based on all of this:
-- 1. keep quantity > 0, price > 0, invoice not like 'C%'
--    -> excludes cancellations, negative-quantity transactions,
--       zero-price rows, and negative-price accounting adjustments
-- 2. this defines revenue as gross sales from valid positive transactions,
--    not net revenue after returns or cancellations are deducted.
-- 3. exact duplicate rows were found, so duplicates are removed in 02
--    using ROW_NUMBER().
-- 4. missing customer_id values are retained; customer-level analysis
--    excludes rows without an identifiable customer.
-- ------------------------------------------------------------
