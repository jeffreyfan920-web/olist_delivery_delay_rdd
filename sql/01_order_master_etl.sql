-- ============================================================================
-- 01_order_master_etl.sql
-- Purpose: Build a strict 1-to-1 order-level master table across 7 Olist
--          relational tables, preventing 1-to-Many join explosions from
--          payments, order items, and duplicate order reviews.
-- Dialect: DuckDB SQL (ANSI-compatible CTEs & Window Functions)
-- Mirrors: notebooks/olist_delivery_delay_rdd.ipynb (Sections 1-3)
-- ============================================================================

CREATE OR REPLACE TABLE order_master AS
WITH orders_clean AS (
    -- Base table: delivered orders with valid actual & estimated delivery timestamps
    SELECT
        order_id,
        customer_id,
        order_status,
        CAST(order_purchase_timestamp AS TIMESTAMP)      AS order_purchase_ts,
        CAST(order_delivered_customer_date AS TIMESTAMP) AS order_delivered_ts,
        CAST(order_estimated_delivery_date AS TIMESTAMP) AS order_estimated_ts
    FROM olist_orders
    WHERE order_status = 'delivered'
      AND order_delivered_customer_date IS NOT NULL
      AND order_estimated_delivery_date IS NOT NULL
),

payments_agg AS (
    -- Pre-aggregate 1-to-Many payments to strict order_id grain
    SELECT
        order_id,
        SUM(payment_value)         AS total_payment,
        MAX(payment_installments)  AS max_installments,
        COUNT(payment_sequential)  AS n_payment_methods
    FROM olist_order_payments
    GROUP BY order_id
),

items_ranked AS (
    -- Rank items within each order by price DESC to identify primary seller & product
    SELECT
        order_id,
        order_item_id,
        product_id,
        seller_id,
        price,
        freight_value,
        ROW_NUMBER() OVER (
            PARTITION BY order_id
            ORDER BY price DESC, order_item_id ASC
        ) AS price_rank
    FROM olist_order_items
),

items_agg AS (
    -- Pre-aggregate 1-to-Many order items to strict order_id grain
    SELECT
        order_id,
        SUM(price)                                          AS total_price,
        SUM(freight_value)                                  AS total_freight,
        COUNT(order_item_id)                                AS n_items,
        COUNT(DISTINCT seller_id)                           AS n_sellers,
        MAX(CASE WHEN price_rank = 1 THEN seller_id END)    AS main_seller_id,
        MAX(CASE WHEN price_rank = 1 THEN product_id END)   AS main_product_id
    FROM items_ranked
    GROUP BY order_id
),

reviews_ranked AS (
    -- Deduplicate 1-to-Many reviews per order by keeping the most recent review
    SELECT
        order_id,
        review_score,
        CAST(review_creation_date AS TIMESTAMP) AS review_creation_ts,
        ROW_NUMBER() OVER (
            PARTITION BY order_id
            ORDER BY CAST(review_creation_date AS TIMESTAMP) DESC, review_id DESC
        ) AS review_rank
    FROM olist_order_reviews
),

reviews_clean AS (
    SELECT
        order_id,
        review_score,
        review_creation_ts
    FROM reviews_ranked
    WHERE review_rank = 1
)

SELECT
    o.order_id,
    o.customer_id,
    c.customer_unique_id,
    c.customer_zip_code_prefix,
    c.customer_state,
    o.order_status,
    o.order_purchase_ts,
    STRFTIME(o.order_purchase_ts, '%Y-%m') AS purchase_ym,
    o.order_delivered_ts,
    o.order_estimated_ts,
    -- Date-level truncation so afternoon arrivals on Day 0 count as on-time (delay_days = 0)
    DATE_DIFF(
        'day',
        DATE_TRUNC('day', o.order_estimated_ts),
        DATE_TRUNC('day', o.order_delivered_ts)
    ) AS delay_days,
    CASE
        WHEN DATE_DIFF(
            'day',
            DATE_TRUNC('day', o.order_estimated_ts),
            DATE_TRUNC('day', o.order_delivered_ts)
        ) > 0 THEN 1
        ELSE 0
    END AS is_delayed,
    p.total_payment,
    p.max_installments,
    p.n_payment_methods,
    i.total_price,
    i.total_freight,
    i.n_items,
    i.n_sellers,
    i.main_seller_id,
    i.main_product_id,
    pr.product_category_name,
    COALESCE(ct.product_category_name_english, pr.product_category_name, 'unknown') AS product_category_name_english,
    pr.product_weight_g,
    r.review_score,
    r.review_creation_ts
FROM orders_clean AS o
LEFT JOIN olist_customers AS c
    ON o.customer_id = c.customer_id
LEFT JOIN payments_agg AS p
    ON o.order_id = p.order_id
LEFT JOIN items_agg AS i
    ON o.order_id = i.order_id
LEFT JOIN reviews_clean AS r
    ON o.order_id = r.order_id
LEFT JOIN olist_products AS pr
    ON i.main_product_id = pr.product_id
LEFT JOIN product_category_name_translation AS ct
    ON pr.product_category_name = ct.product_category_name;


-- ============================================================================
-- Data Quality Audit: Verify 1-to-1 Order Grain Preservation (No Join Explosion)
-- ============================================================================
SELECT
    COUNT(*)                              AS master_rows,
    COUNT(DISTINCT order_id)              AS distinct_orders,
    (
        SELECT COUNT(*)
        FROM olist_orders
        WHERE order_status = 'delivered'
          AND order_delivered_customer_date IS NOT NULL
          AND order_estimated_delivery_date IS NOT NULL
    )                                     AS expected_delivered_orders,
    CASE
        WHEN COUNT(*) = COUNT(DISTINCT order_id)
         AND COUNT(*) = (
             SELECT COUNT(*)
             FROM olist_orders
             WHERE order_status = 'delivered'
               AND order_delivered_customer_date IS NOT NULL
               AND order_estimated_delivery_date IS NOT NULL
         )
        THEN 'PASS: Strict 1-to-1'
        ELSE 'FAIL: Join Explosion Detected'
    END                                   AS grain_check_status
FROM order_master;
