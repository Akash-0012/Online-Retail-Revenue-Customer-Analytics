-- 04 | RFM and cohort retention, independent customer-level sources.
-- Recency: days since last purchase at fixed snapshot (2011-12-10).
-- Frequency: distinct positive invoices. Monetary: total qualifying sales.
-- First purchase means first observed purchase, not a lifetime acquisition date.

CREATE TABLE customer_rfm_base AS
SELECT f.customer_id, a.snapshot_date - MAX(f.invoice_date)::date AS recency_days,
       COUNT(DISTINCT f.invoice) AS frequency,
       ROUND(SUM(f.revenue),2) AS monetary,
       MIN(f.invoice_date)::date AS first_purchase_date,
       a.snapshot_date - MIN(f.invoice_date)::date AS customer_age_days,
       SUM(f.revenue) AS monetary_exact, a.snapshot_date
FROM final_sales f CROSS JOIN analysis_period a
WHERE f.customer_id IS NOT NULL GROUP BY f.customer_id, a.snapshot_date;
ALTER TABLE customer_rfm_base ADD PRIMARY KEY (customer_id);

-- PERCENT_RANK places identical values in the same score band.
-- Scoring uses monetary rounded to cents; monetary_exact is for reporting.
-- Groups need not have identical counts; unlike NTILE, ties remain intact.
CREATE TABLE customer_rfm_scores AS
SELECT *,
       LEAST(5, 1 + FLOOR(5 * PERCENT_RANK() OVER (ORDER BY recency_days DESC)))::int AS r_score,
       LEAST(5, 1 + FLOOR(5 * PERCENT_RANK() OVER (ORDER BY frequency)))::int AS f_score,
       LEAST(5, 1 + FLOOR(5 * PERCENT_RANK() OVER (ORDER BY monetary)))::int AS m_score
FROM customer_rfm_base;

-- Project-defined, mutually exclusive rules. First 60 observed days take
-- priority over demonstrated monetary value, a documented lifecycle choice.
CREATE TABLE customer_rfm_segments AS
SELECT *, r_score + f_score + m_score AS rfm_total,
       CASE
           WHEN customer_age_days <= 60 THEN 'New Customer'
           WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4 THEN 'Champions'
           WHEN r_score >= 4 AND f_score >= 3 AND m_score >= 3 THEN 'Loyal Customers'
           WHEN m_score >= 4 AND r_score >= 3 THEN 'Big Spenders'
           WHEN r_score = 3 THEN 'Needs Attention'
           WHEN r_score <= 2 AND f_score >= 4 AND m_score >= 4 THEN 'At Risk (High Value)'
           WHEN r_score <= 2 AND f_score >= 3 THEN 'At Risk'
           WHEN r_score <= 2 AND f_score <= 2 THEN 'Lost / Hibernating'
           ELSE 'Other'
       END AS segment
FROM customer_rfm_scores;
ALTER TABLE customer_rfm_segments ADD PRIMARY KEY (customer_id);

SELECT segment, COUNT(*) AS customers, ROUND(AVG(recency_days),1) AS avg_recency_days,
       ROUND(AVG(frequency),1) AS avg_frequency,
       ROUND(SUM(monetary_exact),2) AS sales_value,
       ROUND(100.0 * SUM(monetary_exact)/SUM(SUM(monetary_exact)) OVER (),2) AS identified_sales_share_pct
FROM customer_rfm_segments GROUP BY segment ORDER BY sales_value DESC;

-- Cohort month is the first observed purchase month.
CREATE TABLE customer_cohorts AS
SELECT customer_id, DATE_TRUNC('month', first_purchase_date)::date AS cohort_month
FROM customer_rfm_base;
ALTER TABLE customer_cohorts ADD PRIMARY KEY (customer_id);

CREATE TABLE customer_monthly_activity AS
SELECT DISTINCT customer_id, DATE_TRUNC('month', invoice_date)::date AS activity_month
FROM final_sales WHERE customer_id IS NOT NULL;
ALTER TABLE customer_monthly_activity ADD PRIMARY KEY (customer_id, activity_month);

-- Detail table retained for audit; Tableau should use the aggregate grid below.
CREATE TABLE cohort_retention_base AS
SELECT c.cohort_month, a.customer_id,
       ((EXTRACT(YEAR FROM a.activity_month)-EXTRACT(YEAR FROM c.cohort_month))*12
        + EXTRACT(MONTH FROM a.activity_month)-EXTRACT(MONTH FROM c.cohort_month))::int AS month_number
FROM customer_monthly_activity a JOIN customer_cohorts c USING (customer_id);
ALTER TABLE cohort_retention_base ADD PRIMARY KEY (cohort_month, customer_id, month_number);

-- Include observed zero-activity periods, but no future or partial edge months.
-- One row per cohort and month offset; denominator never changes with activity.
CREATE TABLE cohort_retention_summary AS
WITH sizes AS (
    SELECT cohort_month, COUNT(*) AS cohort_size FROM customer_cohorts GROUP BY cohort_month
), bounds AS (
    SELECT DATE_TRUNC('month',first_date)::date
               + CASE WHEN EXTRACT(DAY FROM first_date) = 1 THEN INTERVAL '0 months' ELSE INTERVAL '1 month' END AS first_full_month,
           DATE_TRUNC('month',last_date)::date
               - CASE WHEN last_date = (DATE_TRUNC('month',last_date) + INTERVAL '1 month' - INTERVAL '1 day')::date
                      THEN INTERVAL '0 months' ELSE INTERVAL '1 month' END AS last_full_month
    FROM analysis_period
), grid AS (
    SELECT s.cohort_month, s.cohort_size, g.activity_month::date AS activity_month,
           ((EXTRACT(YEAR FROM g.activity_month)-EXTRACT(YEAR FROM s.cohort_month))*12
            + EXTRACT(MONTH FROM g.activity_month)-EXTRACT(MONTH FROM s.cohort_month))::int AS month_number
    FROM sizes s CROSS JOIN bounds b
    CROSS JOIN LATERAL GENERATE_SERIES(s.cohort_month::timestamp, b.last_full_month, INTERVAL '1 month') AS g(activity_month)
    WHERE s.cohort_month >= b.first_full_month
), activity AS (
    SELECT cohort_month, month_number, COUNT(*) AS active_customers
    FROM cohort_retention_base GROUP BY cohort_month, month_number
)
SELECT g.cohort_month, g.activity_month, g.month_number, g.cohort_size,
       COALESCE(a.active_customers,0) AS active_customers,
       COALESCE(a.active_customers,0)::numeric / g.cohort_size AS retention_rate
FROM grid g LEFT JOIN activity a USING (cohort_month, month_number);
ALTER TABLE cohort_retention_summary ADD PRIMARY KEY (cohort_month, month_number);

SELECT cohort_month, month_number, cohort_size, active_customers,
       ROUND(100 * retention_rate,2) AS retention_pct
FROM cohort_retention_summary ORDER BY cohort_month, month_number;
