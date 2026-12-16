-- =============================================================================
-- 02_star_schema_modeling.sql
-- Purpose: Build Analytics Star Schema (Dimensions + Fact Table) for BI & SQL
-- Engine:  DuckDB SQL
-- =============================================================================

-- 1. Dimension: Date (dim_date)
CREATE OR REPLACE TABLE dim_date AS
WITH bounds AS (
    SELECT MIN(order_date) AS min_d, MAX(order_date) AS max_d FROM stg_orders_clean
),
series AS (
    SELECT UNNEST(GENERATE_SERIES(min_d, max_d, INTERVAL 1 DAY))::DATE AS date_key
    FROM bounds
)
SELECT
    date_key,
    EXTRACT(YEAR FROM date_key)::INTEGER AS year,
    EXTRACT(QUARTER FROM date_key)::INTEGER AS quarter,
    EXTRACT(MONTH FROM date_key)::INTEGER AS month_num,
    STRFTIME(date_key, '%Y-%m') AS year_month,
    STRFTIME(date_key, '%b %Y') AS month_label,
    EXTRACT(ISODOW FROM date_key)::INTEGER AS day_of_week,
    STRFTIME(date_key, '%A') AS day_name,
    CASE WHEN EXTRACT(ISODOW FROM date_key) IN (6, 7) THEN TRUE ELSE FALSE END AS is_weekend
FROM series;

-- 2. Dimension: Product (dim_product)
CREATE OR REPLACE TABLE dim_product AS
WITH cat_mode AS (
    SELECT
        product_id,
        category,
        ROW_NUMBER() OVER (PARTITION BY product_id ORDER BY COUNT(*) DESC) AS rn
    FROM stg_orders_clean
    GROUP BY product_id, category
),
stats AS (
    SELECT
        product_id,
        ROUND(AVG(unit_price), 2) AS avg_unit_price,
        COUNT(*) AS total_orders,
        ROUND(SUM(net_revenue), 2) AS total_net_revenue
    FROM stg_orders_clean
    GROUP BY product_id
)
SELECT
    c.product_id AS product_key,
    CONCAT(c.category, ' · SKU-', c.product_id) AS product_name,
    c.category AS product_category,
    s.avg_unit_price,
    s.total_orders,
    s.total_net_revenue
FROM cat_mode c
JOIN stats s ON c.product_id = s.product_id
WHERE c.rn = 1;

-- 3. Dimension: Customer (dim_customer)
CREATE OR REPLACE TABLE dim_customer AS
WITH primary_channel AS (
    SELECT
        customer_id,
        channel,
        device_type,
        ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY COUNT(*) DESC) AS rn
    FROM stg_orders_clean
    GROUP BY customer_id, channel, device_type
),
cust_agg AS (
    SELECT
        customer_id,
        MIN(order_date) AS first_order_date,
        MAX(order_date) AS last_order_date,
        DATE_TRUNC('month', MIN(order_date))::DATE AS cohort_month,
        COUNT(DISTINCT order_id) AS total_orders,
        SUM(CASE WHEN is_returned THEN 1 ELSE 0 END) AS returned_orders,
        SUM(quantity) AS total_units,
        ROUND(SUM(net_revenue), 2) AS lifetime_value
    FROM stg_orders_clean
    GROUP BY customer_id
)
SELECT
    c.customer_id AS customer_key,
    p.channel AS primary_channel,
    p.device_type AS primary_device,
    c.first_order_date,
    c.last_order_date,
    c.cohort_month,
    STRFTIME(c.cohort_month, '%Y-%m') AS cohort_label,
    c.total_orders,
    c.returned_orders,
    c.total_units,
    c.lifetime_value,
    CASE WHEN c.total_orders > 1 THEN TRUE ELSE FALSE END AS is_repeat_customer
FROM cust_agg c
JOIN primary_channel p ON c.customer_id = p.customer_id AND p.rn = 1;

-- 4. Fact Table: Orders (fact_orders)
CREATE OR REPLACE TABLE fact_orders AS
SELECT
    order_id,
    order_date AS date_key,
    order_ts,
    customer_id AS customer_key,
    product_id AS product_key,
    category AS product_category,
    channel,
    device_type,
    payment_method,
    delivery_status,
    is_returned,
    shipping_days,
    quantity,
    unit_price,
    gross_revenue,
    net_revenue
FROM stg_orders_clean;
