-- 02_data_cleaning.sql
-- building the clean table based on what I found in 01.
-- flow: raw_retail -> clean_sales (valid rows + revenue column) ->
-- final_sales (duplicates removed) -> validation checks

-- keeping only real sales rows:
-- quantity > 0        -> drops returns and other negative-quantity
--                         reversal/adjustment transactions
-- price > 0            -> drops free/zero-price rows and the negative
--                         "bad debt" adjustment entries
-- invoice not like 'C%' -> drops cancelled orders
--
-- important: this means "revenue" from here on is GROSS sales revenue
-- (valid positive transactions only), not net revenue after returns.
-- returns/cancellations are deliberately excluded, not netted off.
CREATE TABLE clean_sales AS
SELECT *
FROM raw_retail
WHERE quantity > 0
  AND price > 0
  AND invoice NOT LIKE 'C%';

SELECT COUNT(*) AS clean_rows
FROM clean_sales;

-- adding a revenue column so I'm not recalculating qty*price everywhere
ALTER TABLE clean_sales
ADD COLUMN revenue NUMERIC(12,4);

UPDATE clean_sales
SET revenue = quantity * price;

SELECT ROUND(SUM(revenue), 2) AS total_revenue
FROM clean_sales;

-- should be 0, just confirming nothing bad slipped through the filter
SELECT COUNT(*) AS invalid_rows
FROM clean_sales
WHERE quantity <= 0
   OR price <= 0
   OR invoice LIKE 'C%';

-- checking for duplicates again on the clean table
SELECT SUM(duplicate_count - 1) AS extra_duplicate_rows
FROM (
    SELECT COUNT(*) AS duplicate_count
    FROM clean_sales
    GROUP BY invoice,
             stock_code,
             description,
             quantity,
             invoice_date,
             price,
             customer_id,
             country,
             revenue
    HAVING COUNT(*) > 1
) AS duplicates;

-- how much revenue is sitting in the duplicate rows (would get double
-- counted if I didn't remove them)
SELECT ROUND(SUM(revenue), 2) AS duplicate_revenue
FROM (
    SELECT *,
           ROW_NUMBER() OVER (
               PARTITION BY invoice, stock_code, description, quantity,
                            invoice_date, price, customer_id, country
           ) AS rn
    FROM clean_sales
) AS t
WHERE rn > 1;

-- final table - one row per unique combination, duplicates removed.
-- no ORDER BY needed inside the window here since invoice is already
-- part of the partition key, so it wouldn't break any ties anyway -
-- and since these are exact duplicates it genuinely doesn't matter
-- which copy of a duplicate row survives.
CREATE TABLE final_sales AS
SELECT *
FROM (
    SELECT *,
           ROW_NUMBER() OVER (
               PARTITION BY invoice, stock_code, description, quantity,
               invoice_date, price, customer_id, country
           ) AS rn
    FROM clean_sales
) t
WHERE rn = 1;

-- should be 0
SELECT COUNT(*) AS duplicate_rows
FROM (
    SELECT invoice, stock_code, description, quantity, invoice_date, price, customer_id, country
    FROM final_sales
    GROUP BY invoice, stock_code, description, quantity, invoice_date, price, customer_id, country
    HAVING COUNT(*) > 1
) t;

SELECT COUNT(*) AS final_rows
FROM final_sales;

-- side check - this dataset is known for having multiple description
-- spellings for the same stock_code (typos, caps etc). decision: from
-- here on, stock_code is the product identifier for anything product-level,
-- not description (description is just used as a display label).
SELECT stock_code,
       COUNT(DISTINCT description) AS distinct_descriptions
FROM final_sales
GROUP BY stock_code
HAVING COUNT(DISTINCT description) > 1
ORDER BY distinct_descriptions DESC
LIMIT 20;

-- what % of revenue (not just rows) comes from sales with no customer_id
-- attached. rows missing an id and revenue missing an id aren't
-- necessarily the same %, worth checking properly instead of assuming.
SELECT
    ROUND(
        100.0 * SUM(CASE WHEN customer_id IS NULL THEN revenue ELSE 0 END)
        / SUM(revenue),
        2
    ) AS pct_revenue_without_customer_id
FROM final_sales;

-- -----------------------------------------------------------
-- final validation before moving on to 03 - everything below
-- should come back clean (0 / expected values) or this table
-- isn't actually ready to analyze yet
-- -----------------------------------------------------------
SELECT COUNT(*) AS null_invoice FROM final_sales WHERE invoice IS NULL;
SELECT COUNT(*) AS null_stock_code FROM final_sales WHERE stock_code IS NULL;
SELECT COUNT(*) AS invalid_quantity FROM final_sales WHERE quantity <= 0;
SELECT COUNT(*) AS invalid_price FROM final_sales WHERE price <= 0;
SELECT COUNT(*) AS cancelled_rows_left FROM final_sales WHERE invoice LIKE 'C%';
