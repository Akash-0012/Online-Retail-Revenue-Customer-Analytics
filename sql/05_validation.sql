-- 05 | Assertions from independently audited historical source.
DO $validation$
BEGIN
    IF (SELECT COUNT(*) FROM raw_retail) <> 1067371
       OR (SELECT COUNT(*) FROM clean_sales) <> 1041670
       OR (SELECT COUNT(*) FROM final_sales) <> 1007913 THEN
        RAISE EXCEPTION 'Unexpected source or cleaned row counts.';
    END IF;
    IF EXISTS (SELECT 1 FROM final_sales WHERE invoice IS NULL OR BTRIM(invoice) = ''
               OR stock_code IS NULL OR BTRIM(stock_code) = '' OR invoice_date IS NULL
               OR country IS NULL OR BTRIM(country) = '' OR quantity <= 0 OR price <= 0
               OR quantity IS NULL OR price IS NULL OR invoice LIKE 'C%'
               OR revenue IS DISTINCT FROM quantity * price
               OR (customer_id IS NOT NULL AND BTRIM(customer_id) = ''))
       OR EXISTS (SELECT 1 FROM final_sales GROUP BY invoice, stock_code, description,
                    quantity, invoice_date, price, customer_id, country HAVING COUNT(*) > 1)
       OR EXISTS (SELECT 1 FROM final_sales GROUP BY invoice HAVING COUNT(DISTINCT customer_id) > 1
                   OR COUNT(DISTINCT country) > 1 OR COUNT(DISTINCT invoice_date::date) > 1
                   OR (COUNT(customer_id) > 0 AND COUNT(customer_id) < COUNT(*))) THEN
        RAISE EXCEPTION 'Invalid lines, duplicates or inconsistent invoice grain.';
    END IF;
    IF (SELECT SUM(revenue) FROM final_sales) IS DISTINCT FROM 20476260.448::numeric
       OR (SELECT COUNT(DISTINCT invoice) FROM final_sales) <> 40077
       OR (SELECT COUNT(DISTINCT customer_id) FROM final_sales) <> 5878
       OR (SELECT SUM(revenue) FROM final_sales WHERE customer_id IS NOT NULL) IS DISTINCT FROM 17374804.268::numeric
       OR (SELECT COUNT(*) FROM final_sales WHERE customer_id IS NULL) <> 228488
       OR (SELECT COUNT(*) FROM vw_customer_performance WHERE orders > 1) <> 4255
       OR (SELECT first_date FROM analysis_period) <> DATE '2009-12-01'
       OR (SELECT last_date FROM analysis_period) <> DATE '2011-12-09' THEN
        RAISE EXCEPTION 'Headline benchmarks differ from independent audit.';
    END IF;
    RAISE NOTICE 'PASS: source counts, sales KPIs and invoice grain';

    -- Compare every line in both directions, including duplicate multiplicity.
    IF to_regclass('public.final_sales') IS NOT NULL THEN
    IF EXISTS (
        (SELECT invoice, stock_code, description, quantity, invoice_date, price, customer_id, country, revenue FROM final_sales
         EXCEPT ALL
         SELECT invoice, stock_code, description, quantity, invoice_date, price, customer_id, country, revenue FROM public.final_sales)
        UNION ALL
        (SELECT invoice, stock_code, description, quantity, invoice_date, price, customer_id, country, revenue FROM public.final_sales
         EXCEPT ALL
         SELECT invoice, stock_code, description, quantity, invoice_date, price, customer_id, country, revenue FROM final_sales)
    ) THEN RAISE EXCEPTION 'Original and candidate sales tables differ at line level.'; END IF;
    RAISE NOTICE 'PASS: original/candidate exact sales reconciliation';
    ELSE
        RAISE NOTICE 'SKIP: no legacy public.final_sales; independent data benchmarks still required';
    END IF;

    IF (SELECT COUNT(*) FROM vw_sales_reporting) <> 1007913
       OR (SELECT SUM(revenue) FROM vw_sales_reporting) IS DISTINCT FROM 20476260.448::numeric
       OR (SELECT sales_value FROM vw_product_performance WHERE stock_code = '85099B') IS DISTINCT FROM 180569.34::numeric
       OR (SELECT SUM(revenue) FROM vw_sales_reporting WHERE stock_code = '85123A') IS DISTINCT FROM 257724.71::numeric
       OR (SELECT stock_code FROM vw_product_performance ORDER BY sales_value DESC, stock_code LIMIT 1) IS DISTINCT FROM '22423'
       OR (SELECT COUNT(DISTINCT sales_month) FROM vw_sales_reporting WHERE is_full_calendar_month) <> 24
       OR EXISTS (SELECT 1 FROM vw_sales_reporting WHERE sales_month = DATE '2011-12-01' AND is_full_calendar_month)
       OR (SELECT SUM(revenue) FROM final_sales WHERE invoice_date >= DATE '2010-01-01' AND invoice_date < DATE '2010-12-01') IS DISTINCT FROM 9011647.694::numeric
       OR (SELECT SUM(revenue) FROM final_sales WHERE invoice_date >= DATE '2011-01-01' AND invoice_date < DATE '2011-12-01') IS DISTINCT FROM 9182867.744::numeric THEN
        RAISE EXCEPTION 'Product, reporting grain or comparable period validation failed.';
    END IF;
    RAISE NOTICE 'PASS: product rankings, reporting grain and comparable periods';

    IF (SELECT COUNT(*) FROM customer_rfm_segments) <> 5878
       OR (SELECT SUM(monetary_exact) FROM customer_rfm_segments) IS DISTINCT FROM 17374804.268::numeric
       OR EXISTS (SELECT 1 FROM customer_rfm_segments WHERE segment IS NULL OR r_score NOT BETWEEN 1 AND 5
                    OR f_score NOT BETWEEN 1 AND 5 OR m_score NOT BETWEEN 1 AND 5)
       OR EXISTS (SELECT 1 FROM customer_rfm_segments GROUP BY recency_days HAVING COUNT(DISTINCT r_score) > 1)
       OR EXISTS (SELECT 1 FROM customer_rfm_segments GROUP BY frequency HAVING COUNT(DISTINCT f_score) > 1)
       OR EXISTS (SELECT 1 FROM customer_rfm_segments GROUP BY monetary HAVING COUNT(DISTINCT m_score) > 1)
       OR (SELECT COUNT(*) FROM customer_rfm_segments WHERE segment = 'Champions') <> 1249
       OR (SELECT COUNT(*) FROM customer_rfm_segments WHERE segment = 'At Risk (High Value)') <> 198
       OR (SELECT COUNT(*) FROM customer_rfm_segments WHERE segment = 'Lost / Hibernating') <> 1644 THEN
        RAISE EXCEPTION 'RFM scores or segment benchmarks differ.';
    END IF;
    RAISE NOTICE 'PASS: RFM ties, totals and segment benchmarks';

    IF (SELECT COUNT(*) FROM cohort_retention_summary) <> 300
       OR EXISTS (SELECT 1 FROM cohort_retention_summary WHERE month_number < 0
                   OR active_customers > cohort_size OR retention_rate NOT BETWEEN 0 AND 1
                   OR (month_number = 0 AND active_customers <> cohort_size)
                   OR activity_month >= DATE '2011-12-01')
       OR EXISTS (SELECT 1 FROM cohort_retention_summary GROUP BY cohort_month
                      HAVING COUNT(DISTINCT cohort_size) <> 1)
       OR (SELECT cohort_size FROM cohort_retention_summary WHERE cohort_month = DATE '2009-12-01' AND month_number = 0) IS DISTINCT FROM 955::bigint
       OR (SELECT ROUND(100 * retention_rate,2) FROM cohort_retention_summary WHERE cohort_month = DATE '2009-12-01' AND month_number = 1) IS DISTINCT FROM 35.29::numeric
       OR (SELECT ROUND(100 * retention_rate,2) FROM cohort_retention_summary WHERE cohort_month = DATE '2009-12-01' AND month_number = 2) IS DISTINCT FROM 33.40::numeric
       OR EXISTS (SELECT 1 FROM cohort_retention_summary s
           WHERE s.cohort_size <> (SELECT COUNT(*) FROM customer_cohorts c WHERE c.cohort_month = s.cohort_month)
              OR s.active_customers <> (SELECT COUNT(*) FROM cohort_retention_base b
                    WHERE b.cohort_month = s.cohort_month AND b.month_number = s.month_number)) THEN
        RAISE EXCEPTION 'Cohort grid or retention denominator validation failed.';
    END IF;
    RAISE NOTICE 'PASS: cohort grid, individual denominators, active counts and endpoint exclusion';
END;
$validation$;

SELECT current_schema() AS candidate_schema,
       (SELECT COUNT(*) FROM final_sales) AS cleaned_lines,
       (SELECT ROUND(SUM(revenue),2) FROM final_sales) AS sales_value,
       (SELECT COUNT(DISTINCT invoice) FROM final_sales) AS orders,
       (SELECT COUNT(*) FROM customer_rfm_segments) AS identified_customers,
       (SELECT COUNT(*) FROM cohort_retention_summary) AS cohort_cells;
