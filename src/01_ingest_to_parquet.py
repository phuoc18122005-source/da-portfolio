"""
Step 1: Ingest Raw 2024–2025 E-Commerce Orders CSV into ZSTD Parquet Staging
----------------------------------------------------------------------------
Dataset: millat/e-commerce-orders (HuggingFace Public, Apr 2024 – Apr 2025)
"""

from pathlib import Path
import time
import duckdb
import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
RAW_CSV = ROOT / "data" / "raw" / "ecommerce_orders_2024_2025.csv"
STAGING_PATH = ROOT / "data" / "staging" / "raw_orders.parquet"


def main() -> None:
    if not RAW_CSV.exists():
        raise FileNotFoundError(f"Raw dataset not found at {RAW_CSV}.")

    t0 = time.time()
    print(f"[1/3] Reading raw 2024-2025 CSV: {RAW_CSV.name} ...")
    df = pd.read_csv(RAW_CSV)

    df["order_id"] = df["order_id"].astype(str).str.strip()
    df["customer_id"] = pd.to_numeric(df["customer_id"], errors="coerce")
    df["product_id"] = pd.to_numeric(df["product_id"], errors="coerce")
    df["category"] = df["category"].astype(str).str.strip()
    df["price"] = pd.to_numeric(df["price"], errors="coerce")
    df["quantity"] = pd.to_numeric(df["quantity"], errors="coerce")
    df["order_date"] = pd.to_datetime(df["order_date"], errors="coerce")
    df["shipping_date"] = pd.to_datetime(df["shipping_date"], errors="coerce")

    STAGING_PATH.parent.mkdir(parents=True, exist_ok=True)
    con = duckdb.connect()
    con.register("df_raw", df)
    con.execute(f"COPY df_raw TO '{STAGING_PATH.as_posix()}' (FORMAT PARQUET, COMPRESSION ZSTD)")
    con.close()

    print(f"      Saved {len(df):,} raw rows to {STAGING_PATH.relative_to(ROOT)} in {time.time() - t0:.2f}s.")


if __name__ == "__main__":
    main()
