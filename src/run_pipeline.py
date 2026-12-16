"""
End-to-End E-Commerce Retention & Market Basket Analytics Pipeline
------------------------------------------------------------------
Run with: python src/run_pipeline.py
"""

import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCRIPTS = [
    ROOT / "src" / "01_ingest_to_parquet.py",
    ROOT / "src" / "02_run_sql_warehouse.py",
    ROOT / "src" / "03_export_dashboard_data.py",
]


def main() -> None:
    print("=" * 68)
    print("  E-COMMERCE END-TO-END ANALYTICS PIPELINE (Python + DuckDB SQL)")
    print("=" * 68)
    for script in SCRIPTS:
        res = subprocess.run([sys.executable, str(script)], check=False)
        if res.returncode != 0:
            print(f"\nPipeline failed at {script.name} with exit code {res.returncode}.")
            sys.exit(res.returncode)
    print("\nAll 3 pipeline stages completed successfully!")


if __name__ == "__main__":
    main()
