-- ============================================================================
-- 00_create_schema_postgres.sql
-- Purpose: Define PostgreSQL staging tables matching the 7 Olist Kaggle CSVs
--          used in downstream ETL, cohort retention, and commercial sizing.
-- Usage:   psql -d olist -f sql/00_create_schema_postgres.sql
--          Then load CSVs via psql \copy (see sql/README.md).
-- ============================================================================

DROP TABLE IF EXISTS olist_orders CASCADE;
CREATE TABLE olist_orders (
    order_id                        TEXT PRIMARY KEY,
    customer_id                     TEXT NOT NULL,
    order_status                    TEXT,
    order_purchase_timestamp        TIMESTAMP,
    order_approved_at               TIMESTAMP,
    order_delivered_carrier_date    TIMESTAMP,
    order_delivered_customer_date   TIMESTAMP,
    order_estimated_delivery_date   TIMESTAMP
);

DROP TABLE IF EXISTS olist_customers CASCADE;
CREATE TABLE olist_customers (
    customer_id                     TEXT PRIMARY KEY,
    customer_unique_id              TEXT NOT NULL,
    customer_zip_code_prefix        TEXT,
    customer_city                   TEXT,
    customer_state                  TEXT
);

DROP TABLE IF EXISTS olist_order_items CASCADE;
CREATE TABLE olist_order_items (
    order_id                        TEXT NOT NULL,
    order_item_id                   INTEGER NOT NULL,
    product_id                      TEXT,
    seller_id                       TEXT,
    shipping_limit_date             TIMESTAMP,
    price                           NUMERIC(12, 2),
    freight_value                   NUMERIC(12, 2),
    PRIMARY KEY (order_id, order_item_id)
);

DROP TABLE IF EXISTS olist_order_payments CASCADE;
CREATE TABLE olist_order_payments (
    order_id                        TEXT NOT NULL,
    payment_sequential              INTEGER NOT NULL,
    payment_type                    TEXT,
    payment_installments            INTEGER,
    payment_value                   NUMERIC(12, 2),
    PRIMARY KEY (order_id, payment_sequential)
);

DROP TABLE IF EXISTS olist_order_reviews CASCADE;
CREATE TABLE olist_order_reviews (
    review_id                       TEXT,
    order_id                        TEXT NOT NULL,
    review_score                    INTEGER,
    review_comment_title            TEXT,
    review_comment_message          TEXT,
    review_creation_date            TIMESTAMP,
    review_answer_timestamp         TIMESTAMP
);

DROP TABLE IF EXISTS olist_products CASCADE;
CREATE TABLE olist_products (
    product_id                      TEXT PRIMARY KEY,
    product_category_name           TEXT,
    product_name_lenght             INTEGER,
    product_description_lenght      INTEGER,
    product_photos_qty              INTEGER,
    product_weight_g                NUMERIC(12, 2),
    product_length_cm               NUMERIC(12, 2),
    product_height_cm               NUMERIC(12, 2),
    product_width_cm                NUMERIC(12, 2)
);

DROP TABLE IF EXISTS product_category_name_translation CASCADE;
CREATE TABLE product_category_name_translation (
    product_category_name           TEXT PRIMARY KEY,
    product_category_name_english   TEXT
);
