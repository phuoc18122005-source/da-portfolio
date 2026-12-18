-- =============================================================================
-- 03_analytics_marts.sql
-- Purpose: Analytics Marts for Executive KPIs, Cohort Retention, RFM,
--          Marketing Channel / Return Rate, and Cross-Category Next-Best-Offer
-- Engine:  DuckDB SQL
-- =============================================================================

-- 1. Monthly Revenue, Orders & Return Rate KPIs
CREATE OR REPLACE TABLE mart_monthly_kpis AS
WITH monthly AS (
    SELECT
        d.year_month,
        d.month_label,
        COUNT(DISTINCT f.order_id) AS orders,
        COUNT(DISTINCT f.customer_key) AS active_customers,
        SUM(f.quantity) AS units_sold,
        ROUND(SUM(f.gross_revenue), 2) AS gross_revenue,
        ROUND(SUM(f.net_revenue), 2) AS revenue,
        COUNT(DISTINCT CASE WHEN NOT f.is_returned THEN f.order_id END) AS net_orders,
        ROUND(SUM(f.net_revenue) / NULLIF(COUNT(DISTINCT CASE WHEN NOT f.is_returned THEN f.order_id END), 0), 2) AS aov,
        ROUND(100.0 * SUM(CASE WHEN f.is_returned THEN 1 ELSE 0 END) / COUNT(*), 2) AS return_rate_pct,
        ROUND(AVG(f.shipping_days), 2) AS avg_shipping_days
    FROM fact_orders f
    JOIN dim_date d ON f.date_key = d.date_key
    GROUP BY d.year_month, d.month_label
),
new_customers AS (
    SELECT cohort_label AS year_month, COUNT(DISTINCT customer_key) AS new_customers
    FROM dim_customer
    GROUP BY cohort_label
)
SELECT
    m.year_month,
    m.month_label,
    m.orders,
    m.active_customers,
    COALESCE(n.new_customers, 0) AS new_customers,
    m.active_customers - COALESCE(n.new_customers, 0) AS returning_customers,
    m.units_sold,
    m.gross_revenue,
    m.revenue,
    m.aov,
    m.return_rate_pct,
    m.avg_shipping_days,
    ROUND(
        100.0 * (m.revenue - LAG(m.revenue) OVER (ORDER BY m.year_month))
        / NULLIF(LAG(m.revenue) OVER (ORDER BY m.year_month), 0),
        2
    ) AS mom_revenue_growth_pct
FROM monthly m
LEFT JOIN new_customers n ON m.year_month = n.year_month
ORDER BY m.year_month;

-- 2. Cohort Retention Matrix (Monthly, Apr 2024 – Apr 2025)
CREATE OR REPLACE TABLE mart_cohort_retention AS
WITH customer_months AS (
    SELECT DISTINCT
        f.customer_key,
        c.cohort_month,
        c.cohort_label,
        DATE_TRUNC('month', f.date_key)::DATE AS order_month
    FROM fact_orders f
    JOIN dim_customer c ON f.customer_key = c.customer_key
),
cohort_index AS (
    SELECT
        cohort_month,
        cohort_label,
        (EXTRACT(YEAR FROM order_month) - EXTRACT(YEAR FROM cohort_month)) * 12
        + (EXTRACT(MONTH FROM order_month) - EXTRACT(MONTH FROM cohort_month)) AS month_index,
        COUNT(DISTINCT customer_key) AS active_customers
    FROM customer_months
    GROUP BY cohort_month, cohort_label, month_index
),
cohort_sizes AS (
    SELECT cohort_month, active_customers AS cohort_size
    FROM cohort_index
    WHERE month_index = 0
)
SELECT
    ci.cohort_label,
    cs.cohort_size,
    ci.month_index::INTEGER AS month_index,
    ci.active_customers,
    ROUND(100.0 * ci.active_customers / cs.cohort_size, 2) AS retention_rate_pct
FROM cohort_index ci
JOIN cohort_sizes cs ON ci.cohort_month = cs.cohort_month
ORDER BY ci.cohort_label, ci.month_index;

-- 3. RFM Customer Segmentation
CREATE OR REPLACE TABLE mart_rfm_customers AS
WITH snapshot AS (
    SELECT MAX(date_key) + INTERVAL 1 DAY AS snapshot_date FROM fact_orders
),
rfm_base AS (
    SELECT
        f.customer_key,
        c.primary_channel,
        c.primary_device,
        DATEDIFF('day', MAX(f.date_key), (SELECT snapshot_date FROM snapshot))::INTEGER AS recency_days,
        COUNT(DISTINCT f.order_id)::INTEGER AS frequency,
        ROUND(SUM(f.net_revenue), 2) AS monetary
    FROM fact_orders f
    JOIN dim_customer c ON f.customer_key = c.customer_key
    WHERE NOT f.is_returned
    GROUP BY f.customer_key, c.primary_channel, c.primary_device
),
rfm_scores AS (
    SELECT
        *,
        NTILE(5) OVER (ORDER BY recency_days DESC) AS r_score,
        NTILE(5) OVER (ORDER BY frequency ASC, monetary ASC) AS f_score,
        NTILE(5) OVER (ORDER BY monetary ASC) AS m_score
    FROM rfm_base
)
SELECT
    customer_key,
    primary_channel,
    primary_device,
    recency_days,
    frequency,
    monetary,
    r_score,
    f_score,
    m_score,
    CONCAT(r_score, f_score, m_score) AS rfm_code,
    CASE
        WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4 THEN 'Champions'
        WHEN r_score >= 3 AND f_score >= 4 THEN 'Loyal Customers'
        WHEN r_score >= 4 AND f_score BETWEEN 2 AND 3 THEN 'Potential Loyalists'
        WHEN r_score >= 4 AND f_score = 1 THEN 'Recent Customers'
        WHEN r_score BETWEEN 2 AND 3 AND f_score BETWEEN 2 AND 3 THEN 'Needs Attention'
        WHEN r_score <= 2 AND f_score >= 4 THEN 'At Risk (High Value)'
        WHEN r_score <= 2 AND f_score BETWEEN 2 AND 3 THEN 'About to Sleep'
        ELSE 'Hibernating / Lost'
    END AS rfm_segment
FROM rfm_scores;

CREATE OR REPLACE TABLE mart_rfm_summary AS
SELECT
    rfm_segment,
    COUNT(*) AS customer_count,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS customer_share_pct,
    ROUND(SUM(monetary), 2) AS total_revenue,
    ROUND(100.0 * SUM(monetary) / SUM(SUM(monetary)) OVER (), 2) AS revenue_share_pct,
    ROUND(AVG(recency_days), 1) AS avg_recency_days,
    ROUND(AVG(frequency), 2) AS avg_frequency,
    ROUND(AVG(monetary), 2) AS avg_monetary
FROM mart_rfm_customers
GROUP BY rfm_segment
ORDER BY total_revenue DESC;

-- 4. Cross-Category Next-Best-Offer Affinity (Pure SQL Customer Basket Self-Join)
-- Measures which product categories the same customer buys across their lifecycle
CREATE OR REPLACE TABLE mart_market_basket AS
WITH total_cust AS (
    SELECT COUNT(DISTINCT customer_key) AS n_cust FROM fact_orders WHERE NOT is_returned
),
cust_cat AS (
    SELECT DISTINCT customer_key, product_category
    FROM fact_orders
    WHERE NOT is_returned
),
cat_counts AS (
    SELECT product_category, COUNT(*) AS cat_customers
    FROM cust_cat
    GROUP BY product_category
),
pair_counts AS (
    SELECT
        a.product_category AS item_a_name,
        b.product_category AS item_b_name,
        COUNT(*) AS co_occurrence_customers
    FROM cust_cat a
    JOIN cust_cat b
      ON a.customer_key = b.customer_key
     AND a.product_category <> b.product_category
    GROUP BY a.product_category, b.product_category
)
SELECT
    pc.item_a_name,
    pc.item_b_name,
    pc.co_occurrence_customers AS co_occurrence_baskets,
    ca.cat_customers AS item_a_customers,
    cb.cat_customers AS item_b_customers,
    ROUND(100.0 * pc.co_occurrence_customers / tc.n_cust, 2) AS support_pct,
    ROUND(100.0 * pc.co_occurrence_customers / ca.cat_customers, 2) AS confidence_a_to_b_pct,
    ROUND(
        (pc.co_occurrence_customers::DOUBLE / tc.n_cust)
        / ((ca.cat_customers::DOUBLE / tc.n_cust) * (cb.cat_customers::DOUBLE / tc.n_cust)),
        3
    ) AS lift
FROM pair_counts pc
JOIN cat_counts ca ON pc.item_a_name = ca.product_category
JOIN cat_counts cb ON pc.item_b_name = cb.product_category
CROSS JOIN total_cust tc
ORDER BY confidence_a_to_b_pct DESC, lift DESC;

-- 5. Category, Channel & Payment Performance Marts
CREATE OR REPLACE TABLE mart_category_performance AS
SELECT
    product_category,
    COUNT(DISTINCT order_id) AS orders,
    SUM(quantity) AS units_sold,
    ROUND(SUM(net_revenue), 2) AS revenue,
    ROUND(100.0 * SUM(net_revenue) / SUM(SUM(net_revenue)) OVER (), 2) AS revenue_share_pct,
    ROUND(100.0 * SUM(CASE WHEN is_returned THEN 1 ELSE 0 END) / COUNT(*), 2) AS return_rate_pct,
    ROUND(AVG(unit_price), 2) AS avg_unit_price
FROM fact_orders
GROUP BY product_category
ORDER BY revenue DESC;

CREATE OR REPLACE TABLE mart_channel_performance AS
SELECT
    channel,
    COUNT(DISTINCT customer_key) AS customers,
    COUNT(DISTINCT order_id) AS orders,
    COUNT(DISTINCT CASE WHEN NOT is_returned THEN order_id END) AS net_orders,
    ROUND(SUM(net_revenue), 2) AS revenue,
    ROUND(SUM(net_revenue) / NULLIF(COUNT(DISTINCT CASE WHEN NOT is_returned THEN order_id END), 0), 2) AS aov,
    ROUND(100.0 * SUM(CASE WHEN is_returned THEN 1 ELSE 0 END) / COUNT(*), 2) AS return_rate_pct,
    ROUND(AVG(shipping_days), 2) AS avg_shipping_days
FROM fact_orders
GROUP BY channel
ORDER BY revenue DESC;

CREATE OR REPLACE TABLE mart_device_payment AS
SELECT
    device_type,
    payment_method,
    COUNT(DISTINCT order_id) AS orders,
    ROUND(SUM(net_revenue), 2) AS revenue,
    ROUND(100.0 * SUM(CASE WHEN is_returned THEN 1 ELSE 0 END) / COUNT(*), 2) AS return_rate_pct
FROM fact_orders
GROUP BY device_type, payment_method
ORDER BY revenue DESC;
