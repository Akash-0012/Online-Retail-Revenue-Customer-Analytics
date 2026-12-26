-- Execute with psql -X -1 -v ON_ERROR_STOP=1 -v candidate_schema=retail_portfolio_v2 -f Run_Upgrade.sql
-- This file is the entry point: run it once instead of executing five scripts manually.
-- The -1 flag wraps the workflow in one transaction; ON_ERROR_STOP stops psql on a failure.
-- The runner expects the original dataset to have already been imported into public.raw_retail.
\pset pager off
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
-- Build in a new schema so the already working public tables remain untouched.
-- An existing schema name causes the run to stop rather than overwrite an earlier result.
CREATE SCHEMA :"candidate_schema";
SET LOCAL search_path TO :"candidate_schema", pg_catalog;
-- Expose the imported columns to the analysis without copying or editing the source.
-- The following scripts use that view and write their results inside the new schema.
CREATE VIEW raw_retail AS
SELECT invoice, stock_code, description, quantity, invoice_date, price, customer_id, country
FROM public.raw_retail;
\echo Phase 1: source exploration
\ir sql/01_data_exploration.sql
\echo Phase 2: cleaning
\ir sql/02_data_cleaning.sql
\echo Phase 3: business analysis
\ir sql/03_business_analysis.sql
\echo Phase 4: customer segmentation and retention
\ir sql/04_customer_segmentation.sql
-- The final checks are part of the same transaction. A failed assertion aborts the run;
-- with the documented psql flags, none of the partially built analysis is committed.
\echo Phase 5: validation
\ir sql/05_validation.sql
\echo All assertions passed. Transaction will now commit.
