# Power BI Implementation Guide — E-Commerce Analytics (2024–2025)

Hướng dẫn nạp 12 bảng dữ liệu sạch từ `data/powerbi_export/` vào **Power BI Desktop** để dựng báo cáo 3 trang chuẩn doanh nghiệp.

## Bước 1: Nạp dữ liệu & Thiết lập Star Schema
1. Mở **Power BI Desktop** → **Get Data** → **Text/CSV** → nạp các bảng trong `data/powerbi_export/`:
   - **Fact:** `fact_orders.csv`
   - **Dimensions:** `dim_date.csv`, `dim_customer.csv`, `dim_product.csv`
   - **Marts:** `mart_cohort_retention.csv`, `mart_rfm_customers.csv`, `mart_market_basket.csv`
2. Chọn `dim_date` → **Mark as date table** (`date_key`).
3. Trong **Model View**, thiết lập quan hệ 1-to-Many:
   - `dim_date[date_key]` (1) → (*) `fact_orders[date_key]`
   - `dim_customer[customer_key]` (1) → (*) `fact_orders[customer_key]`
   - `dim_product[product_key]` (1) → (*) `fact_orders[product_key]`
   - `dim_customer[customer_key]` (1) → (1) `mart_rfm_customers[customer_key]`

## Bước 2: Thêm công thức DAX
Tạo bảng `_Measures` và dán các công thức trong [`dax_measures.dax`](./dax_measures.dax).

## Bước 3: Dựng 3 Trang Dashboard
- **Trang 1 (Tổng quan & Kênh Marketing):** KPI Cards (`Net Revenue`, `Total Orders`, `AOV`, `Repeat Purchase Rate %`, `Return Rate %`), biểu đồ cột+đường theo tháng, và hiệu suất 4 kênh (`Paid Search`, `Social`, `Email`, `Organic`).
- **Trang 2 (Cohort Retention & RFM):** Matrix Heatmap cho `mart_cohort_retention` + Clustered Bar Chart so sánh `% Khách hàng` vs `% Doanh thu` theo phân khúc RFM.
- **Trang 3 (Bán chéo & Hoàn hàng):** Scatter Plot `support_pct` vs `confidence_a_to_b_pct` (kích thước = `lift`) + bảng phân tích tỷ lệ hoàn đơn theo danh mục & phương thức thanh toán.
