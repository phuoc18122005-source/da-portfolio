# E-Commerce Retention, Return Rate & Cross-Sell Analytics (2024–2025 End-to-End Portfolio)

Dự án **Data Analytics End-to-End** sử dụng bộ dữ liệu TMĐT công khai **04/2024 – 04/2025** (`millat/e-commerce-orders` trên HuggingFace — **10,000 đơn hàng**, **2,713 khách hàng**, **999 SKU**, **4 kênh Marketing** và **5 phương thức thanh toán**).

---

## 1. Tóm tắt Kết quả Kinh doanh (100% số liệu thật từ Pipeline)

| Chủ đề | Phát hiện chính | Đề xuất hành động |
| :--- | :--- | :--- |
| **Doanh thu & Hoàn đơn** | Doanh thu gộp **$5.33M**, thất thoát do hoàn đơn (502 đơn · **5.02%**) là **$262.2K** → Doanh thu thuần **$5.07M** (AOV: **$507.27**, giao hàng TB **4.01 ngày**). | Giảm 20% tỷ lệ hoàn đơn (xuống ~4.0%) giúp bảo toàn trực tiếp **+$52,437/năm**. |
| **Phân khúc RFM (Pareto)** | Nhóm **Champions (20.7% khách)** đóng góp **47.4% doanh thu ($2.40M)**; Champions + Loyal đóng góp **62.1% ($3.15M)**. | Giữ chân VIP bằng ưu tiên mở bán & tích điểm thay vì giảm giá đại trà. |
| **Cơ hội Win-Back** | **432 khách** nhóm *At Risk* & *About to Sleep* từng chi **$786.8K**. | Kéo lại **15%** qua chuỗi email tự động Day-60 mang về thêm **+$118,026**. |
| **Cohort Retention** | Tỷ lệ quay lại sau tháng đầu (M+1) đạt **20.2%**, sau đó giữ ổn định **20.3% (M+3)** và **21.9% (M+6)**; tổng tỷ lệ mua lại cả năm đạt **79.1%**. | Tập trung chăm sóc & gửi voucher đơn thứ 2 trong **30 ngày đầu** sau khi mua lần đầu. |
| **Bán chéo (Cross-Sell)** | Pure-SQL Self-Join cho thấy khách mua **Books** có **44.2%** mua thêm **Home** và **44.0%** mua thêm **Clothing** (Lift 1.10x). | Áp dụng ma trận Next-Best-Offer cho mục gợi ý mua thêm & email cross-sell. |

---

## 2. Kiến trúc End-to-End

```mermaid
flowchart LR
    A["Raw 2024–2025 CSV\n(10,000 orders)"] -->|Python + ZSTD| B["Staging Parquet\n(raw_orders.parquet)"]
    B -->|SQL Audit & SLA| C["stg_orders_clean\nGross vs Net Revenue"]
    C -->|DuckDB Star Schema| D["Data Warehouse\nfact_orders + 3 Dims"]
    D -->|Window & Self-Join| E["Analytics Marts\nCohort · RFM · Channel · Cross-Sell"]
    E --> F["Interactive Web Dashboard\n(Apache ECharts)"]
    E --> G["Power BI Export\n(12 CSVs + 25+ DAX)"]
```

---

## 3. Chạy lại toàn bộ Pipeline (~2 giây)

```bash
pip install pandas duckdb
python src/run_pipeline.py
python -m http.server 8765 --directory web
```

---

## 4. Mẫu viết vào CV (Tiếng Anh & Tiếng Việt)

### English (Resume)
> **E-Commerce Retention, Return Rate & Cross-Sell Analytics (2024–2025 End-to-End)** | *Python, DuckDB SQL, Power BI, DAX, ECharts*
> - Engineered an end-to-end ETL & Star Schema warehouse in Python and DuckDB SQL on **10,000 e-commerce orders (Apr 2024 – Apr 2025)**, auditing Gross vs. Net Revenue ($5.33M gross / $5.07M net), delivery SLA (4.01 days), and return rates (5.02%).
> - Built SQL-native **Cohort Retention**, **RFM Segmentation**, and **Cross-Category Affinity** marts, revealing that Champions (20.7% of buyers) drive 47.4% of revenue and quantifying **+$170.5K** in combined annual uplift from a 15% at-risk win-back (+$118K) and 20% return reduction (+$52.4K).
> - Delivered a **5-tab interactive web dashboard** (Apache ECharts) and a **Power BI Star Schema & DAX kit (25+ measures)** for executive decision-making.

### Tiếng Việt (CV)
> **Phân tích Giữ chân Khách hàng, Hoàn đơn & Bán chéo TMĐT 2024–2025 (End-to-End)** | *Python, DuckDB SQL, Power BI, DAX, ECharts*
> - Xây dựng pipeline ETL & mô hình **Star Schema** (Python + DuckDB SQL) trên **10.000 đơn hàng TMĐT giai đoạn 04/2024 – 04/2025**, tách bạch Doanh thu gộp ($5.33M) / thuần ($5.07M), đo lường SLA giao hàng (4.01 ngày) và tỷ lệ hoàn đơn (5.02%).
> - Triển khai **Cohort Retention**, **RFM Segmentation** và **Cross-Category Affinity** thuần SQL, phát hiện nhóm Champions (20.7% khách) tạo 47.4% doanh thu và định lượng cơ hội tăng thêm **+$170.5K/năm** từ chiến dịch Win-Back (+$118K) và giảm 20% hoàn đơn (+$52.4K).
> - Đóng gói **Interactive Web Dashboard 5 tab** (ECharts) cùng bộ **Power BI Star Schema + 25 công thức DAX** phục vụ báo cáo quản trị.
