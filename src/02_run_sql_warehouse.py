"""
Step 2: Execute DuckDB SQL Star Schema Pipeline & Export Power BI CSVs
----------------------------------------------------------------------
Dataset: Modern E-Commerce Orders (Apr 2024 – Apr 2025)
"""

from pathlib import Path
import os
import time
import duckdb

ROOT = Path(__file__).resolve().parents[1]
DB_PATH = ROOT / "data" / "warehouse" / "ecommerce_dw.duckdb"
SQL_DIR = ROOT / "sql"
PBI_DIR = ROOT / "data" / "powerbi_export"

SQL_SCRIPTS = [
    "01_staging_cleaning.sql",
    "02_star_schema_modeling.sql",
    "03_analytics_marts.sql",
]

EXPORT_TABLES = [
    "fact_orders",
    "dim_date",
    "dim_customer",
    "dim_product",
    "mart_monthly_kpis",
    "mart_cohort_retention",
    "mart_rfm_customers",
    "mart_rfm_summary",
    "mart_market_basket",
    "mart_category_performance",
    "mart_channel_performance",
    "mart_device_payment",
]


def main() -> None:
    t0 = time.time()
    os.chdir(ROOT)
    DB_PATH.parent.mkdir(parents=True, exist_ok=True)
    PBI_DIR.mkdir(parents=True, exist_ok=True)

    # Clear old CSV exports to keep folder clean
    for old_csv in PBI_DIR.glob("*.csv"):
        old_csv.unlink()

    print(f"[2/3] Building DuckDB Star Schema Warehouse at {DB_PATH.relative_to(ROOT)} ...")
    con = duckdb.connect(str(DB_PATH))

    for script_name in SQL_SCRIPTS:
        sql_text = (SQL_DIR / script_name).read_text(encoding="utf-8")
        print(f"      Executing {script_name} ...")
        con.execute(sql_text)

    dq = con.execute("SELECT * FROM dq_audit_summary").fetchdf().iloc[0].to_dict()
    fact_row = con.execute("""
        SELECT COUNT(*), ROUND(SUM(gross_revenue), 2), ROUND(SUM(net_revenue), 2),
               ROUND(100.0 * SUM(CASE WHEN is_returned THEN 1 ELSE 0 END) / COUNT(*), 2)
        FROM fact_orders
    """).fetchone()
    cust_row = con.execute("""
        SELECT COUNT(*), SUM(CASE WHEN is_repeat_customer THEN 1 ELSE 0 END)
        FROM dim_customer
    """).fetchone()

    print("\n      === 2024-2025 Warehouse Summary ===")
    print(f"      Raw rows ingested:    {int(dq['total_raw_rows']):,}")
    print(f"      Returned orders:      {int(dq['returned_orders']):,} ({fact_row[3]}%)")
    print(f"      Gross / Net Revenue:  ${fact_row[1]:,.2f} / ${fact_row[2]:,.2f}")
    print(f"      Unique customers:     {cust_row[0]:,} | Repeat: {cust_row[1]:,} ({100.0 * cust_row[1] / cust_row[0]:.1f}%)")

    print(f"\n      Exporting {len(EXPORT_TABLES)} Star Schema & Mart tables to {PBI_DIR.relative_to(ROOT)}/ ...")
    for table in EXPORT_TABLES:
        out_csv = PBI_DIR / f"{table}.csv"
        con.execute(f"COPY {table} TO '{out_csv.as_posix()}' (HEADER, DELIMITER ',')")

    con.close()
    print(f"      Warehouse build & Power BI export completed in {time.time() - t0:.2f}s.")


if __name__ == "__main__":
    main()
