# Olist SQL Analytics Layer (PostgreSQL)

This folder implements the relational schema, strict `1-to-1` ETL, customer retention cohort logic, and commercial delay-sizing queries in **PostgreSQL (14+)**, mirroring and extending the Python ETL in [`notebooks/olist_delivery_delay_rdd.ipynb`](../notebooks/olist_delivery_delay_rdd.ipynb).

## Scripts

| Script | Purpose | Key PostgreSQL Patterns |
| :--- | :--- | :--- |
| [`00_create_schema_postgres.sql`](00_create_schema_postgres.sql) | Defines staging DDL tables (`PRIMARY KEY`, `NUMERIC`, `TIMESTAMP`) for the 7 Olist CSVs | DDL schema design, explicit data types |
| [`01_order_master_etl.sql`](01_order_master_etl.sql) | Enforces strict `1-to-1` order-level granularity across 7 tables + runs a grain integrity audit | Multi-CTE pipeline, `ROW_NUMBER()` deduplication & primary-item selection, `DATE_TRUNC` date arithmetic, `TO_CHAR` |
| [`02_cohort_retention.sql`](02_cohort_retention.sql) | Builds customer-level repeat-purchase flags with 90-day right-censoring adjustment + delay-bucket & monthly cohort summaries | `ROW_NUMBER()`, `LEAD()`, `EXTRACT(EPOCH FROM ...)`, `INTERVAL '90 days'`, `MAX() OVER ()` |
| [`03_delay_commercial_sizing.sql`](03_delay_commercial_sizing.sql) | Quantifies state-level Pareto delay concentration, category GMV exposure, and `+1` / `+2` day ETA buffer impact | Window-function Pareto cumulative share, conditional aggregation, `::NUMERIC` rounding |

## How to Run (PostgreSQL / `psql`)

1. Create a database and staging tables:
   ```bash
   createdb olist
   psql -d olist -f sql/00_create_schema_postgres.sql
   ```
2. Load the Olist Kaggle CSVs via `\copy` inside `psql` (replace `/path/to/olist` with your CSV directory):
   ```sql
   \copy olist_orders FROM '/path/to/olist/olist_orders_dataset.csv' CSV HEADER;
   \copy olist_customers FROM '/path/to/olist/olist_customers_dataset.csv' CSV HEADER;
   \copy olist_order_items FROM '/path/to/olist/olist_order_items_dataset.csv' CSV HEADER;
   \copy olist_order_payments FROM '/path/to/olist/olist_order_payments_dataset.csv' CSV HEADER;
   \copy olist_order_reviews FROM '/path/to/olist/olist_order_reviews_dataset.csv' CSV HEADER;
   \copy olist_products FROM '/path/to/olist/olist_products_dataset.csv' CSV HEADER;
   \copy product_category_name_translation FROM '/path/to/olist/product_category_name_translation.csv' CSV HEADER;
   ```
3. Run the analytical pipeline:
   ```bash
   psql -d olist -f sql/01_order_master_etl.sql
   psql -d olist -f sql/02_cohort_retention.sql
   psql -d olist -f sql/03_delay_commercial_sizing.sql
   ```
