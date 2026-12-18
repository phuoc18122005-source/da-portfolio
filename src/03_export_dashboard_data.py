"""
Step 3: Export Strict JSON Payload for Interactive Web Dashboard (2024–2025)
----------------------------------------------------------------------------
"""

from pathlib import Path
import json
import math
import duckdb

ROOT = Path(__file__).resolve().parents[1]
DB_PATH = ROOT / "data" / "warehouse" / "ecommerce_dw.duckdb"
OUT_JS = ROOT / "web" / "dashboard" / "data.js"
OUT_JSON = ROOT / "data" / "warehouse" / "dashboard_summary.json"


def sanitize_nans(obj):
    if isinstance(obj, float) and math.isnan(obj):
        return None
    if isinstance(obj, dict):
        return {k: sanitize_nans(v) for k, v in obj.items()}
    if isinstance(obj, list):
        return [sanitize_nans(v) for v in obj]
    return obj


def main() -> None:
    print("[3/3] Generating Interactive Web Dashboard data payload (2024-2025) ...")
    con = duckdb.connect(str(DB_PATH), read_only=True)

    kpi_row = con.execute("""
        SELECT
            ROUND(SUM(gross_revenue), 2) AS gross_revenue,
            ROUND(SUM(net_revenue), 2) AS total_revenue,
            ROUND(SUM(gross_revenue) - SUM(net_revenue), 2) AS returned_revenue_loss,
            COUNT(DISTINCT order_id) AS total_orders,
            COUNT(DISTINCT CASE WHEN NOT is_returned THEN order_id END) AS net_orders,
            COUNT(DISTINCT customer_key) AS total_customers,
            SUM(quantity) AS total_units,
            ROUND(SUM(net_revenue) / NULLIF(COUNT(DISTINCT CASE WHEN NOT is_returned THEN order_id END), 0), 2) AS aov,
            ROUND(SUM(gross_revenue) / NULLIF(COUNT(DISTINCT order_id), 0), 2) AS gross_aov,
            ROUND(100.0 * SUM(CASE WHEN is_returned THEN 1 ELSE 0 END) / COUNT(*), 2) AS return_rate_pct,
            ROUND(AVG(shipping_days), 2) AS avg_shipping_days,
            MIN(date_key)::VARCHAR AS min_date,
            MAX(date_key)::VARCHAR AS max_date
        FROM fact_orders
    """).fetchdf().iloc[0].to_dict()

    repeat_row = con.execute("""
        SELECT
            SUM(CASE WHEN is_repeat_customer THEN 1 ELSE 0 END) AS repeat_customers,
            ROUND(100.0 * SUM(CASE WHEN is_repeat_customer THEN 1 ELSE 0 END) / COUNT(*), 2) AS repeat_rate_pct,
            ROUND(AVG(lifetime_value), 2) AS avg_ltv
        FROM dim_customer
    """).fetchdf().iloc[0].to_dict()

    ret_benchmarks = con.execute("""
        SELECT
            ROUND(AVG(CASE WHEN month_index = 1 THEN retention_rate_pct END), 1) AS avg_m1_retention,
            ROUND(AVG(CASE WHEN month_index = 3 THEN retention_rate_pct END), 1) AS avg_m3_retention,
            ROUND(AVG(CASE WHEN month_index = 6 THEN retention_rate_pct END), 1) AS avg_m6_retention
        FROM mart_cohort_retention
        WHERE cohort_label <= '2025-02'
    """).fetchdf().iloc[0].to_dict()

    dq = con.execute("SELECT * FROM dq_audit_summary").fetchdf().iloc[0].to_dict()
    clean_rows = int(con.execute("SELECT COUNT(*) FROM fact_orders").fetchone()[0])

    monthly = con.execute("SELECT * FROM mart_monthly_kpis ORDER BY year_month").fetchdf().to_dict(orient="records")
    cohort = con.execute("SELECT * FROM mart_cohort_retention ORDER BY cohort_label, month_index").fetchdf().to_dict(orient="records")
    rfm = con.execute("SELECT * FROM mart_rfm_summary ORDER BY total_revenue DESC").fetchdf().to_dict(orient="records")
    baskets = con.execute("SELECT * FROM mart_market_basket ORDER BY confidence_a_to_b_pct DESC, lift DESC").fetchdf().to_dict(orient="records")
    categories = con.execute("SELECT * FROM mart_category_performance ORDER BY revenue DESC").fetchdf().to_dict(orient="records")
    channels = con.execute("SELECT * FROM mart_channel_performance ORDER BY revenue DESC").fetchdf().to_dict(orient="records")
    devices = con.execute("SELECT * FROM mart_device_payment ORDER BY revenue DESC").fetchdf().to_dict(orient="records")

    at_risk_rev = con.execute("""
        SELECT ROUND(SUM(monetary), 2), COUNT(*)
        FROM mart_rfm_customers
        WHERE rfm_segment IN ('At Risk (High Value)', 'About to Sleep')
    """).fetchone()

    payload = sanitize_nans({
        "metadata": {
            "dataset": "Modern E-Commerce Orders (HuggingFace Public · 2024–2025)",
            "currency": "USD ($)",
            "date_range": f"{kpi_row['min_date']} → {kpi_row['max_date']}",
            "generated_by": "DuckDB SQL Star Schema Pipeline",
        },
        "kpis": {
            "gross_revenue": float(kpi_row["gross_revenue"]),
            "total_revenue": float(kpi_row["total_revenue"]),
            "returned_revenue_loss": float(kpi_row["returned_revenue_loss"]),
            "total_orders": int(kpi_row["total_orders"]),
            "net_orders": int(kpi_row["net_orders"]),
            "total_customers": int(kpi_row["total_customers"]),
            "total_units": int(kpi_row["total_units"]),
            "aov": float(kpi_row["aov"]),
            "gross_aov": float(kpi_row["gross_aov"]),
            "return_rate_pct": float(kpi_row["return_rate_pct"]),
            "avg_shipping_days": float(kpi_row["avg_shipping_days"]),
            "repeat_customers": int(repeat_row["repeat_customers"]),
            "repeat_rate_pct": float(repeat_row["repeat_rate_pct"]),
            "avg_ltv": float(repeat_row["avg_ltv"]),
            "avg_m1_retention": float(ret_benchmarks["avg_m1_retention"]),
            "avg_m3_retention": float(ret_benchmarks["avg_m3_retention"]),
            "avg_m6_retention": float(ret_benchmarks["avg_m6_retention"]),
        },
        "data_quality": {
            "total_raw_rows": int(dq["total_raw_rows"]),
            "clean_fact_rows": clean_rows,
            "returned_orders": int(dq["returned_orders"]),
            "pending_orders": int(dq["pending_orders"]),
            "missing_key_rows": int(dq["missing_key_rows"]),
            "invalid_value_rows": int(dq["invalid_value_rows"]),
            "invalid_ship_date_rows": int(dq["invalid_ship_date_rows"]),
        },
        "opportunity": {
            "at_risk_revenue": float(at_risk_rev[0] or 0),
            "at_risk_customers": int(at_risk_rev[1] or 0),
            "winback_15pct_impact": round(float(at_risk_rev[0] or 0) * 0.15, 2),
            "return_reduction_20pct_impact": round(float(kpi_row["returned_revenue_loss"]) * 0.20, 2),
        },
        "monthly": monthly,
        "cohort": cohort,
        "rfm": rfm,
        "baskets": baskets,
        "categories": categories,
        "channels": channels,
        "devices": devices,
    })

    con.close()

    OUT_JSON.write_text(json.dumps(payload, indent=2, allow_nan=False), encoding="utf-8")
    OUT_JS.parent.mkdir(parents=True, exist_ok=True)
    OUT_JS.write_text(
        "// Auto-generated from DuckDB Warehouse (2024-2025 E-Commerce Dataset)\n"
        f"window.DASHBOARD_DATA = {json.dumps(payload, indent=2, allow_nan=False)};\n",
        encoding="utf-8",
    )
    print(f"      Exported 2024-2025 analytics payload to {OUT_JS.relative_to(ROOT)}.")


if __name__ == "__main__":
    main()
