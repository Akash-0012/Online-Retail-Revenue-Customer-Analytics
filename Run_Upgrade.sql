-- Execute with psql -X -1 -v ON_ERROR_STOP=1 -v candidate_schema=retail_portfolio_v2 -f Run_Upgrade.sql
\pset pager off
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
CREATE SCHEMA :"candidate_schema";
SET LOCAL search_path TO :"candidate_schema", pg_catalog;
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
\echo Phase 5: validation
\ir sql/05_validation.sql
\echo All assertions passed. Transaction will now commit.
