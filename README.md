# E-Commerce Retention, Return Rate & Cross-Sell Analytics (2024–2025)

[![Live Portfolio](https://img.shields.io/badge/Live-Portfolio%20(VI%2FEN)-2563eb?style=for-the-badge)](https://phuoc18122005-source.github.io/da-portfolio/)
[![Live Dashboard](https://img.shields.io/badge/Live-Interactive%20Dashboard-10b981?style=for-the-badge)](https://phuoc18122005-source.github.io/da-portfolio/dashboard/)

An end-to-end **Data Analytics** project built on **10,000 e-commerce orders (Apr 2024 – Apr 2025)** from the public HuggingFace dataset (`millat/e-commerce-orders`). It covers the full analytical workflow: **Python ingestion (ZSTD Parquet) → DuckDB SQL Star Schema modeling → Cohort Retention, RFM Segmentation & Cross-Category Affinity → Bilingual (VI/EN) Interactive Web Dashboard & Power BI DAX Kit**.

- **Live Portfolio:** https://phuoc18122005-source.github.io/da-portfolio/
- **Live Interactive Dashboard (5 Tabs):** https://phuoc18122005-source.github.io/da-portfolio/dashboard/
- **Author:** Phan Thị Như Phước · [LinkedIn](https://www.linkedin.com/in/ph%C6%B0%E1%BB%9Bc-phan-856931411/) · phuoc18122005@gmail.com

---

## 1. Executive Summary & Key Findings

| Area | Key Metric / Finding | Recommended Action |
| :--- | :--- | :--- |
| **Revenue & Returns** | **$5.33M** gross revenue across **10,000 orders** (`2,713` customers). **502 returned orders (5.02%)** resulted in **$262.2K** lost revenue → **$5.07M net revenue**. **Net AOV: $534.09** (across `9,498` non-returned orders; Gross AOV: `$533.49`). Avg shipping: **4.01 days**. | Reduce return rate by 20% (5.02% → ~4.0%) via better product clarity & QC → **+$52.4K** illustrative gross recovery/yr. |
| **RFM Segmentation (Pareto)** | Across **2,681 net-positive customers** *(32 return-only buyers with $0 net spend excluded)*, **Champions (20.7%)** generate **47.4% ($2.40M)** of net revenue; Champions + Loyal combine for **62.1% ($3.15M)**. | Protect VIPs with early-access & loyalty perks rather than blanket discounting. |
| **Win-Back Sizing** | **432 customers** in *At Risk (High Value)* and *About to Sleep* represent **$786.8K** in historical net spend. | Launch automated Day-60 win-back sequences; a **15% illustrative reactivation scenario** sizes **+$118.0K** *(pre-discount/margin)*. |
| **Cohort Retention** | Month +1 retention averages **20.2%**, stabilizing at **20.3% (M+3)** and **21.9% (M+6)**; overall annual repeat rate is **79.1%**. | Focus onboarding and 2nd-order incentives within the **first 30 days** post-purchase. |
| **Cross-Category Affinity** | Pure-SQL lifecycle self-join shows *Books* buyers have **44.2%** confidence to also buy *Home* and **44.0%** *Clothing* (`1.10x` lift). | Use the Next-Best-Offer matrix to prioritize cross-sell recommendations and test lift via A/B testing. |

---

## 2. End-to-End Architecture

```text
[Raw CSV: 10,000 orders (Apr 2024 – Apr 2025)]
          │  Python Ingestion (type enforcement + ZSTD Parquet)
          ▼
[stg_orders_clean: Gross vs. Net Revenue + Shipping SLA]
          │  DuckDB SQL Star Schema (sql/02_star_schema_modeling.sql)
          ├──► dim_date       (365 days)
          ├──► dim_customer   (2,713 unique customers)
          ├──► dim_product    (999 SKUs · 6 categories)
          └──► fact_orders    (10,000 orders · 9,498 non-returned)
                    │  Window Functions & Self-Join (sql/03_analytics_marts.sql)
                    ├──► mart_cohort_retention
                    ├──► mart_rfm_customers / mart_rfm_summary
                    ├──► mart_channel_performance / mart_category_performance
                    └──► mart_market_basket (Cross-Category Affinity)
                              │
                              ├──► Interactive Web Dashboard (web/dashboard/index.html)
                              └──► Power BI Export (12 CSVs + 25+ DAX measures)
```

---

## 3. Repository Structure

```text
da-portfolio/
├── .github/workflows/deploy-pages.yml   # Automated GitHub Pages deployment
├── data/
│   ├── raw/                             # Source CSV (Apr 2024 – Apr 2025)
│   ├── staging/                         # ZSTD-compressed Parquet
│   ├── warehouse/                       # ecommerce_dw.duckdb + dashboard_summary.json
│   └── powerbi_export/                  # 12 clean Star Schema & Mart CSVs
├── sql/
│   ├── 01_staging_cleaning.sql          # Data quality audit & Gross/Net separation
│   ├── 02_star_schema_modeling.sql      # Dimensional modeling (Fact + 3 Dims)
│   └── 03_analytics_marts.sql           # Cohort, RFM, Channel & Cross-Sell SQL
├── src/
│   ├── 01_ingest_to_parquet.py
│   ├── 02_run_sql_warehouse.py
│   ├── 03_export_dashboard_data.py
│   └── run_pipeline.py                  # Single-command end-to-end runner (~2s)
├── powerbi/
│   ├── dax_measures.dax                 # 25+ ready-to-use DAX measures
│   └── PowerBI_Implementation_Guide.md  # Step-by-step Star Schema & report setup
└── web/
    ├── index.html                       # Bilingual (VI/EN) Portfolio landing page
    ├── styles.css                       # Bento-grid dark theme
    └── dashboard/
        ├── index.html                   # 5-tab interactive dashboard (Apache ECharts)
        └── data.js                      # Auto-generated JSON payload from DuckDB
```

---

## 4. Analytical Caveats & Data Hygiene

- **Partial Boundary Months:** Data spans `2024-04-20` to `2025-04-19`, so `Apr 2024` and `Apr 2025` are partial months and appear lower in monthly volume charts.
- **Pending Orders & Net Revenue:** `502` `Returned` orders are excluded from Net Revenue and Net AOV (`9,498` non-returned orders). `513` `Pending` orders remain included in Net Revenue for top-line reporting and are tracked transparently in Tab 5 (Data Quality).
- **RFM Customer Count (`2,681` vs. `2,713`):** `32` customers whose only orders were returned (`$0` net spend) are excluded from RFM scoring.
- **Public Dataset Distribution:** `millat/e-commerce-orders` is synthetically balanced across categories (~16–17% each), channels (~5% return rate each), and cross-category lifts (`0.98x–1.10x`). All uplift numbers (`+$170.5K/yr` combined) are **illustrative scenario estimates** (pre-discount/margin); in production, statistical significance testing and margin impact would be verified before rollout.

---

## 5. Run Locally

```bash
pip install pandas duckdb
python src/run_pipeline.py

# Preview the web folder locally (matches GitHub Pages output)
python -m http.server 8765 --directory web
```
