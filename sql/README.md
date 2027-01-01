# Olist SQL Analytics Layer (DuckDB / ANSI SQL)

This folder implements the relational ETL, customer retention cohort logic, and commercial delay-sizing queries in **SQL** (tested in **DuckDB**), mirroring and extending the Python ETL in [`notebooks/olist_delivery_delay_rdd.ipynb`](../notebooks/olist_delivery_delay_rdd.ipynb).

## Scripts

| Script | Purpose | Key SQL Patterns |
| :--- | :--- | :--- |
| [`00_load_views_duckdb.sql`](00_load_views_duckdb.sql) | Registers the 7 raw Olist Kaggle CSVs as DuckDB views | `read_csv_auto`, DuckDB session variables |
| [`01_order_master_etl.sql`](01_order_master_etl.sql) | Enforces strict `1-to-1` order-level granularity across 7 tables + runs a grain integrity audit | Multi-CTE pipeline, `ROW_NUMBER()` deduplication & primary-item selection, `DATE_TRUNC` / `DATE_DIFF` |
| [`02_cohort_retention.sql`](02_cohort_retention.sql) | Builds customer-level repeat-purchase flags with 90-day right-censoring adjustment + delay-bucket & monthly cohort summaries | `ROW_NUMBER()`, `LEAD()`, `MAX() OVER ()`, cohort aggregation |
| [`03_delay_commercial_sizing.sql`](03_delay_commercial_sizing.sql) | Quantifies state-level Pareto delay concentration, category GMV exposure, and `+1` / `+2` day ETA buffer impact | Window-function Pareto cumulative share, conditional aggregation, commercial sizing |

## How to Run (DuckDB CLI or Python)

### Option A: DuckDB CLI
```bash
duckdb olist.duckdb \
  -c "SET VARIABLE data_dir = '/path/to/olist_csv_folder';" \
  -c ".read sql/00_load_views_duckdb.sql" \
  -c ".read sql/01_order_master_etl.sql" \
  -c ".read sql/02_cohort_retention.sql" \
  -c ".read sql/03_delay_commercial_sizing.sql"
```

### Option B: Python + `duckdb` + `kagglehub`
```python
import duckdb, kagglehub

data_dir = kagglehub.dataset_download("olistbr/brazilian-ecommerce")
con = duckdb.connect()
con.execute(f"SET VARIABLE data_dir = '{data_dir}';")

for script in [
    "sql/00_load_views_duckdb.sql",
    "sql/01_order_master_etl.sql",
    "sql/02_cohort_retention.sql",
    "sql/03_delay_commercial_sizing.sql",
]:
    with open(script) as f:
        con.execute(f.read())
```
