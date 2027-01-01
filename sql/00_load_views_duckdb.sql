-- ============================================================================
-- 00_load_views_duckdb.sql
-- Purpose: Register raw Olist Kaggle CSV files as DuckDB views so downstream
--          analytical SQL scripts (01, 02, 03) stay portable and clean.
-- Usage:   duckdb olist.duckdb -c "SET VARIABLE data_dir = 'path/to/olist_csvs';" \
--                               -c ".read sql/00_load_views_duckdb.sql"
-- ============================================================================

-- Default directory if not already set by caller
CREATE OR REPLACE VIEW olist_orders AS
SELECT * FROM read_csv_auto(getvariable('data_dir') || '/olist_orders_dataset.csv');

CREATE OR REPLACE VIEW olist_order_items AS
SELECT * FROM read_csv_auto(getvariable('data_dir') || '/olist_order_items_dataset.csv');

CREATE OR REPLACE VIEW olist_order_payments AS
SELECT * FROM read_csv_auto(getvariable('data_dir') || '/olist_order_payments_dataset.csv');

CREATE OR REPLACE VIEW olist_order_reviews AS
SELECT * FROM read_csv_auto(getvariable('data_dir') || '/olist_order_reviews_dataset.csv');

CREATE OR REPLACE VIEW olist_customers AS
SELECT * FROM read_csv_auto(getvariable('data_dir') || '/olist_customers_dataset.csv');

CREATE OR REPLACE VIEW olist_products AS
SELECT * FROM read_csv_auto(getvariable('data_dir') || '/olist_products_dataset.csv');

CREATE OR REPLACE VIEW product_category_name_translation AS
SELECT * FROM read_csv_auto(getvariable('data_dir') || '/product_category_name_translation.csv');
