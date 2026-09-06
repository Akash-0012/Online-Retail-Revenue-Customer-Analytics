-- 04_customer_segmentation.sql
-- goes further than 03 - instead of just listing top customers, this
-- actually groups the customer base into segments (RFM) and tracks
-- whether customers stick around over time (cohort retention).
-- same rule as everywhere else: only customers with an id.

-- ------------------------------------------------------------
-- 1. RFM base metrics
-- recency = days since last order, measured from a fixed snapshot
-- date (day after the last invoice in the whole dataset), so it's
-- comparable across everyone
-- frequency = distinct orders
-- monetary = total revenue
-- first_purchase_date = needed later to tell a genuinely new customer
-- apart from someone who's just been quiet for a while
-- ------------------------------------------------------------

CREATE TABLE customer_rfm_base AS
WITH snapshot AS (
    SELECT MAX(invoice_date)::date + 1 AS snapshot_date
    FROM final_sales
)
SELECT
    f.customer_id,
    (s.snapshot_date - MAX(f.invoice_date)::date) AS recency_days,
    COUNT(DISTINCT f.invoice) AS frequency,
    ROUND(SUM(f.revenue), 2) AS monetary,
    MIN(f.invoice_date)::date AS first_purchase_date,
    (s.snapshot_date - MIN(f.invoice_date)::date) AS customer_age_days
FROM final_sales f
CROSS JOIN snapshot s
WHERE f.customer_id IS NOT NULL
GROUP BY f.customer_id, s.snapshot_date;

SELECT COUNT(*) AS rfm_customers FROM customer_rfm_base;

-- scoring each of the 3 into quintiles. recency is flipped - fewer
-- days since last order = higher score = better
CREATE TABLE customer_rfm_scores AS
SELECT
    customer_id,
    recency_days,
    frequency,
    monetary,
    first_purchase_date,
    customer_age_days,
    NTILE(5) OVER (ORDER BY recency_days DESC) AS r_score,
    NTILE(5) OVER (ORDER BY frequency ASC)     AS f_score,
    NTILE(5) OVER (ORDER BY monetary ASC)      AS m_score
FROM customer_rfm_base;

SELECT
    MIN(r_score) AS min_r_score,
    MAX(r_score) AS max_r_score,
    MIN(f_score) AS min_f_score,
    MAX(f_score) AS max_f_score,
    MIN(m_score) AS min_m_score,
    MAX(m_score) AS max_m_score
FROM customer_rfm_scores;

-- ------------------------------------------------------------
-- 2. Customer segmentation
-- these thresholds are project-defined rules, not an industry
-- standard - picked to make the segments useful for this dataset,
-- not a formula pulled from a textbook.
--
-- new customers are called out FIRST, before any RFM-based segment,
-- using customer_age_days rather than their RFM scores. someone who
-- bought for the first time last week hasn't had the chance to build
-- up frequency or monetary value yet - scoring them normally would
-- mislabel them as low-value/at-risk instead of just new.
--
-- tradeoff worth being upfront about: this means lifecycle stage is
-- prioritized over demonstrated value. a customer who joined 50 days
-- ago and is already spending like a Champion still gets labeled
-- "New Customer" here, not "Champion" - that's a deliberate choice,
-- not an oversight. -- 60 days is a project-defined cutoff (the dataset spans about two years,
-- so ~2 months is a reasonable "still finding their footing" window),
-- not an industry-standard number.
-- ------------------------------------------------------------

CREATE TABLE customer_rfm_segments AS
SELECT
    customer_id,
    recency_days,
    frequency,
    monetary,
    first_purchase_date,
    customer_age_days,
    r_score,
    f_score,
    m_score,
    (r_score + f_score + m_score) AS rfm_total,
    CASE
        WHEN customer_age_days <= 60                         THEN 'New Customer'
        WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4   THEN 'Champions'
        WHEN r_score >= 4 AND f_score >= 3 AND m_score >= 3   THEN 'Loyal Customers'
        WHEN m_score >= 4 AND r_score >= 3                    THEN 'Big Spenders'
        WHEN r_score = 3                                      THEN 'Needs Attention'
        WHEN r_score <= 2 AND f_score >= 4 AND m_score >= 4   THEN 'At Risk (High Value)'
        WHEN r_score <= 2 AND f_score >= 3                    THEN 'At Risk'
        WHEN r_score <= 2 AND f_score <= 2                    THEN 'Lost / Hibernating'
        ELSE 'Other'
    END AS segment
FROM customer_rfm_scores;

SELECT
    COUNT(*) AS total_customers,
    COUNT(DISTINCT customer_id) AS unique_customers,
    COUNT(*) FILTER (WHERE segment IS NULL) AS unassigned_customers
FROM customer_rfm_segments;

-- headline numbers - segment size and how much revenue it's worth
SELECT
    segment,
    COUNT(*) AS customers,
    ROUND(AVG(monetary), 2) AS avg_monetary,
    ROUND(SUM(monetary), 2) AS total_revenue,
    ROUND(100.0 * SUM(monetary) / SUM(SUM(monetary)) OVER (), 1) AS pct_of_total_revenue
FROM customer_rfm_segments
GROUP BY segment
ORDER BY total_revenue DESC;

-- what does a typical customer in each segment actually look like
SELECT
    segment,
    COUNT(*) AS customers,
    ROUND(AVG(recency_days), 1) AS avg_recency_days,
    ROUND(AVG(frequency), 1) AS avg_frequency,
    ROUND(AVG(monetary), 2) AS avg_monetary
FROM customer_rfm_segments
GROUP BY segment
ORDER BY avg_monetary DESC;

-- ------------------------------------------------------------
-- 3. Cohort retention
-- cohort = the month of someone's first ever purchase. then tracking
-- how many of them are still buying in each month after that.
-- ------------------------------------------------------------

CREATE TABLE customer_cohorts AS
SELECT
    customer_id,
    DATE_TRUNC('month', first_purchase_date) AS cohort_month
FROM customer_rfm_base;

CREATE TABLE customer_monthly_activity AS
SELECT DISTINCT
    customer_id,
    DATE_TRUNC('month', invoice_date) AS activity_month
FROM final_sales
WHERE customer_id IS NOT NULL;

-- months since first purchase for every month a customer was active
CREATE TABLE cohort_retention_base AS
SELECT
    c.cohort_month,
    a.customer_id,
    (EXTRACT(YEAR FROM a.activity_month) - EXTRACT(YEAR FROM c.cohort_month)) * 12
      + (EXTRACT(MONTH FROM a.activity_month) - EXTRACT(MONTH FROM c.cohort_month)) AS month_number
FROM customer_monthly_activity a
JOIN customer_cohorts c ON a.customer_id = c.customer_id;

SELECT cohort_month, COUNT(DISTINCT customer_id) AS cohort_size
FROM customer_cohorts
GROUP BY cohort_month
ORDER BY cohort_month;

-- retention % = active in month N / original cohort size.
-- note: the most recent cohorts haven't had enough time to show later
-- month numbers yet (e.g. a Nov 2011 cohort can't have a month-6 value
-- if the data ends in Dec 2011) - those should read as "not enough
-- time has passed", not as 0% retention, when this ends up in a
-- heatmap.
SELECT
    r.cohort_month,
    r.month_number,
    COUNT(DISTINCT r.customer_id) AS active_customers,
    s.cohort_size,
    ROUND(100.0 * COUNT(DISTINCT r.customer_id) / s.cohort_size, 1) AS retention_rate_pct
FROM cohort_retention_base r
JOIN (
    SELECT cohort_month, COUNT(DISTINCT customer_id) AS cohort_size
    FROM customer_cohorts
    GROUP BY cohort_month
) s ON r.cohort_month = s.cohort_month
GROUP BY r.cohort_month, r.month_number, s.cohort_size
ORDER BY r.cohort_month, r.month_number;
