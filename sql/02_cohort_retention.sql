-- ============================================================================
-- 02_cohort_retention.sql
-- Purpose: Build customer-level repeat-purchase flags with 90-day right-
--          censoring adjustment, then summarize retention & review scores
--          by delay bucket and monthly acquisition cohort.
-- Dialect: PostgreSQL (14+)
-- Requires: order_master table created by 01_order_master_etl.sql
-- ============================================================================

-- 1. Build chronological customer order panel with window functions
DROP TABLE IF EXISTS customer_order_panel;

CREATE TABLE customer_order_panel AS
WITH sequenced AS (
    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY customer_unique_id
            ORDER BY order_purchase_ts ASC, order_id ASC
        ) AS order_seq,
        LEAD(order_purchase_ts) OVER (
            PARTITION BY customer_unique_id
            ORDER BY order_purchase_ts ASC, order_id ASC
        ) AS next_purchase_ts,
        MAX(order_purchase_ts) OVER () AS dataset_max_purchase_ts
    FROM order_master
),

with_metrics AS (
    SELECT
        *,
        CASE WHEN order_seq = 1 THEN 1 ELSE 0 END AS is_first_order,
        CASE
            WHEN next_purchase_ts IS NOT NULL
            THEN EXTRACT(EPOCH FROM (next_purchase_ts - order_purchase_ts)) / 86400.0
            ELSE NULL
        END AS days_to_next_order,
        CASE WHEN next_purchase_ts IS NOT NULL THEN 1 ELSE 0 END AS has_repeat_order,
        CASE
            WHEN order_purchase_ts <= (dataset_max_purchase_ts - INTERVAL '90 days') THEN 1
            ELSE 0
        END AS valid_90d_window
    FROM sequenced
)

SELECT
    *,
    CASE
        WHEN days_to_next_order IS NOT NULL AND days_to_next_order <= 90 THEN 1
        ELSE 0
    END AS repeat_90d
FROM with_metrics;


-- ============================================================================
-- 2. First-Time Buyer Retention & Rating Breakdown by Delivery Delay Bucket
--    (Restricted to valid_90d_window = 1 to eliminate right-censoring bias)
-- ============================================================================
WITH bucketed AS (
    SELECT
        *,
        CASE
            WHEN delay_days < 0               THEN '1. Early (< 0d)'
            WHEN delay_days = 0               THEN '2. On-Time (0d)'
            WHEN delay_days BETWEEN 1 AND 3   THEN '3. Mild Delay (1-3d)'
            WHEN delay_days BETWEEN 4 AND 7   THEN '4. Moderate Delay (4-7d)'
            ELSE                                   '5. Severe Delay (8+d)'
        END AS delay_bucket
    FROM customer_order_panel
    WHERE is_first_order = 1
      AND valid_90d_window = 1
)

SELECT
    delay_bucket,
    COUNT(*)                                                                             AS first_orders,
    ROUND((100.0 * COUNT(*) / SUM(COUNT(*)) OVER ())::NUMERIC, 2)                        AS order_share_pct,
    ROUND(AVG(review_score)::NUMERIC, 3)                                                 AS avg_review_score,
    ROUND((100.0 * AVG(CASE WHEN review_score = 1 THEN 1.0 ELSE 0.0 END))::NUMERIC, 2)   AS one_star_rate_pct,
    ROUND((100.0 * AVG(has_repeat_order))::NUMERIC, 2)                                   AS repeat_any_pct,
    ROUND((100.0 * AVG(repeat_90d))::NUMERIC, 2)                                         AS repeat_90d_pct
FROM bucketed
GROUP BY delay_bucket
ORDER BY delay_bucket;


-- ============================================================================
-- 3. Monthly Acquisition Cohort Summary (First-Time Buyers, Valid 90d Window)
-- ============================================================================
SELECT
    purchase_ym                                            AS cohort_month,
    COUNT(*)                                               AS new_customers,
    ROUND((100.0 * AVG(is_delayed))::NUMERIC, 2)           AS late_delivery_rate_pct,
    ROUND(AVG(review_score)::NUMERIC, 3)                   AS avg_review_score,
    ROUND((100.0 * AVG(repeat_90d))::NUMERIC, 2)           AS repeat_90d_pct,
    ROUND(SUM(total_price)::NUMERIC, 2)                    AS cohort_first_order_gmv
FROM customer_order_panel
WHERE is_first_order = 1
  AND valid_90d_window = 1
GROUP BY purchase_ym
ORDER BY cohort_month;
