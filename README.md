# Online Retail Sales & Customer Analytics

PostgreSQL · SQL · Tableau

An analysis of a UK-based online retailer to understand sales performance, identify valuable customers and explore repeat purchasing and cohort retention. The UCI Online Retail II dataset covers 1 December 2009 to 9 December 2011.

## Results

| Metric | Result |
|---|---:|
| Raw transaction lines | 1,067,371 |
| Cleaned qualifying lines | 1,007,913 |
| Qualifying sales value | £20,476,260.45 |
| Distinct orders | 40,077 |
| Identified customers | 5,878 |
| Average order value | £510.92 |
| Repeat customer rate (identified customers) | 72.39% |

Sales value includes positive non-cancelled lines, including positive operational charges; it is not net revenue or profit. AOV is qualifying sales divided by distinct orders. Missing customer IDs are retained in sales totals but excluded from customer-level analysis.

## Dashboards

### Sales performance

![Sales dashboard](images/Retail_Sales_Dashboard.png)

The month and country controls filter the KPI cards, monthly sales and top ten merchandise products. The country comparison uses the month range only so it retains the market context. The monthly trend excludes incomplete December 2011; the all-date KPIs include qualifying transactions in that month.

### Customer segmentation and retention

![Customer dashboard](images/Retail_Customer_Dashboard.png)

RFM scores use recency, distinct order frequency and historical qualifying sales at a fixed snapshot on 10 December 2011. Selecting a segment focuses the sales contribution and value-versus-recency charts; repeat rate and historical cohorts retain their overall context. Cohorts track monthly activity after the first **observed** purchase; blank future cells are not zero retention.

## Key findings and actions

- **Market concentration:** UK sales were £17.41M (85.03% of total). Monitor domestic performance while examining international markets such as EIRE, the Netherlands and Germany separately.
- **Comparable periods:** January–November 2011 sales increased 1.90% versus January–November 2010, despite 4.63% fewer orders; AOV increased 6.84%. Examine product mix, pricing and order size before attributing the change to a cause.
- **Product performance:** Stock code 22423 (REGENCY CAKESTAND 3 TIER) led merchandise sales at £330,590.32. Compare sales value with quantity before making assortment decisions.
- **Repeat behaviour:** 4,255 of 5,878 identified customers bought more than once. Test follow-up campaigns for the 1,623 one-time buyers.
- **Customer value:** Champions (1,249 customers) generated £11.71M, or 67.37% of identified-customer sales. The 198 high-value at-risk customers generated £933,144.75 historically; prioritize a measured reactivation experiment, not an assumed recovery of that amount.
- **Cohort activity:** For the December 2009 cohort of 955 customers, 35.29% purchased in month 1 and 33.40% in month 2. Track repeat activity by cohort and calendar season.

## Data preparation and analysis

1. Examine the raw table, missing fields, cancellations, negative quantities and duplicate rows.
2. Retain positive quantities and prices, non-cancelled invoices; remove 33,757 exact duplicate qualifying lines. With no unique line ID, treating identical rows as duplicates is an assumption.
3. Aggregate sales by month, product stock code and country; use distinct invoices for orders. Merchandise rankings exclude known operational codes.
4. Calculate customer-level RFM using tie-aware percentile ranks and project-defined segment rules (including a 60-day new-customer rule). Calculate retention using distinct active customers divided by the original cohort size.
5. Validate totals, source grains, rankings, segment counts and cohort denominators. Tableau uses separate sales-line, customer and cohort-month sources to avoid multiplying records.

Limits: missing customer IDs account for approximately 15.15% of qualifying sales. No cost or marketing exposure data is available; recommendations are hypotheses, not measured intervention outcomes. Retention means monthly observed activity, not survival probability or confirmed churn.

## Reproduce the SQL analysis

Download [Online Retail II](https://archive.ics.uci.edu/dataset/502/online+retail+ii) from UCI. The source is not bundled. Combine both Excel sheets, retaining all eight original fields. Import the results into PostgreSQL as public.raw_retail with these columns in order:

    CREATE TABLE public.raw_retail (
        invoice varchar(20), stock_code varchar(20), description text,
        quantity integer, invoice_date timestamp, price numeric(12,4),
        customer_id varchar(20), country varchar(100)
    );

Use ISO timestamps when importing CSV and preserve empty customer IDs as SQL NULL. Confirm 1,067,371 rows before running the analysis. From the project root, run:

    psql -X -1 -v ON_ERROR_STOP=1 -v candidate_schema=retail_portfolio_v2 -d online_retail_analytics -f Run_Upgrade.sql

Use your own connection options as needed. The runner creates a new schema and stops if it already exists. It never overwrites public tables. Validation compares against the legacy public sales table only if it exists; independent benchmarks always run.

## Project files

- Run_Upgrade.sql — runs the five stages in a single transaction.
- sql/01_data_exploration.sql — source profiling.
- sql/02_data_cleaning.sql — qualifying lines and exact duplicates.
- sql/03_business_analysis.sql — sales, product, country and customer metrics.
- sql/04_customer_segmentation.sql — RFM and cohort retention.
- sql/05_validation.sql — data and result checks.
- images/ — native dashboard exports.
- Report/Retail_Analysis_Report.pdf — findings, methods, recommendations and limitations.

The live Tableau workbook uses local PostgreSQL and is retained locally; the public portfolio includes static dashboard images and SQL, not a live published Tableau workbook.

**Author:** Akash Singh · MCA student

**Source:** Chen, D. (2012). Online Retail II. UCI Machine Learning Repository. [DOI: 10.24432/C5CG6D](https://doi.org/10.24432/C5CG6D).
