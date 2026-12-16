-- =============================================================================
-- 01_staging_cleaning.sql
-- Dataset: Modern E-Commerce Orders (Apr 2024 – Apr 2025, HuggingFace Public)
-- Purpose: Data Quality Audit & Clean Staging Table
-- Engine:  DuckDB SQL
-- =============================================================================

CREATE OR REPLACE TABLE raw_orders AS
SELECT * FROM read_parquet('data/staging/raw_orders.parquet');

-- 1. Data Quality & Order Status Audit
CREATE OR REPLACE TABLE dq_audit_summary AS
SELECT
    COUNT(*) AS total_raw_rows,
    SUM(CASE WHEN delivery_status = 'Returned' THEN 1 ELSE 0 END) AS returned_orders,
    SUM(CASE WHEN delivery_status = 'Pending' THEN 1 ELSE 0 END) AS pending_orders,
    SUM(CASE WHEN customer_id IS NULL OR order_id IS NULL THEN 1 ELSE 0 END) AS missing_key_rows,
    SUM(CASE WHEN price <= 0 OR quantity <= 0 THEN 1 ELSE 0 END) AS invalid_value_rows,
    SUM(CASE WHEN shipping_date < order_date THEN 1 ELSE 0 END) AS invalid_ship_date_rows
FROM raw_orders;

-- 2. Staging Table (All valid orders with derived metrics & revenue flags)
-- Keeps Returned orders flagged so we can measure Return Rate & Gross vs Net Revenue
CREATE OR REPLACE TABLE stg_orders_clean AS
SELECT DISTINCT
    CAST(order_id AS VARCHAR) AS order_id,
    CAST(CAST(customer_id AS BIGINT) AS VARCHAR) AS customer_id,
    CAST(CAST(product_id AS BIGINT) AS VARCHAR) AS product_id,
    TRIM(CAST(category AS VARCHAR)) AS category,
    ROUND(CAST(price AS DOUBLE), 2) AS unit_price,
    CAST(quantity AS INTEGER) AS quantity,
    ROUND(CAST(price AS DOUBLE) * CAST(quantity AS INTEGER), 2) AS gross_revenue,
    CASE
        WHEN delivery_status = 'Returned' THEN 0.0
        ELSE ROUND(CAST(price AS DOUBLE) * CAST(quantity AS INTEGER), 2)
    END AS net_revenue,
    CAST(order_date AS TIMESTAMP) AS order_ts,
    CAST(order_date AS DATE) AS order_date,
    DATE_TRUNC('month', CAST(order_date AS TIMESTAMP))::DATE AS order_month,
    CAST(shipping_date AS TIMESTAMP) AS shipping_ts,
    DATEDIFF('day', CAST(order_date AS DATE), CAST(shipping_date AS DATE))::INTEGER AS shipping_days,
    TRIM(CAST(delivery_status AS VARCHAR)) AS delivery_status,
    CASE WHEN delivery_status = 'Returned' THEN TRUE ELSE FALSE END AS is_returned,
    TRIM(CAST(payment_method AS VARCHAR)) AS payment_method,
    TRIM(CAST(device_type AS VARCHAR)) AS device_type,
    TRIM(CAST(channel AS VARCHAR)) AS channel,
    TRIM(CAST(customer_segment AS VARCHAR)) AS raw_segment
FROM raw_orders
WHERE order_id IS NOT NULL
  AND customer_id IS NOT NULL
  AND price > 0
  AND quantity > 0;
