# Olist Sales & Logistics Power BI Dashboard

Interactive Power BI report (`Olist_Sales_Logistics_Dashboard.pbix`) built on the **Olist Brazilian E-Commerce** dataset to monitor sales performance, order fulfillment, delivery timeliness, and regional logistics.

## Data Model (Star Schema)

The semantic model connects Olist relational tables around order-level and item-level transactions, paired with a dedicated DAX measures table:

* **Fact Tables:** `olist_orders_dataset`, `olist_order_items_dataset`
* **Dimension Tables:** `olist_customers_dataset`, `olist_products_dataset`
* **Measures Table:** `_key Measures`

## Core DAX KPIs

| Metric | Description |
| :--- | :--- |
| **Total Revenue** | Sum of item sales revenue across delivered/completed orders |
| **Total Orders** | Distinct count of orders (`order_id`) |
| **AOV (Average Order Value)** | `DIVIDE([Total Revenue], [Total Orders])` |
| **On-Time Delivery %** | Share of delivered orders arriving on or before `order_estimated_delivery_date` |

## Interactive Views

* **Executive KPI Strip:** High-level tracking of Total Revenue, AOV, Total Orders, and On-Time Delivery %.
* **Monthly Revenue Trend:** Time-series drilldown across Year and Month.
* **Category Performance:** Ranked revenue breakdown across English product categories (`category_english`).
* **Regional Filtering:** Interactive `customer_state` slicer for regional slicing across Brazilian states.

## How to Open

1. Download [Power BI Desktop](https://powerbi.microsoft.com/desktop/) (free on Windows).
2. Open `Olist_Sales_Logistics_Dashboard.pbix` directly — the Olist dataset is embedded in the model so no external database connection is required.
