-- ============================================================================
-- 03_delay_commercial_sizing.sql
-- Purpose: Quantify commercial exposure of delivery delays across Brazilian
--          states and product categories, and size the impact of a +1/+2 day
--          ETA buffer to prioritize operational & CS interventions.
-- Dialect: PostgreSQL (14+)
-- Requires: order_master table created by 01_order_master_etl.sql
-- ============================================================================

-- ============================================================================
-- 1. State-Level Delay Pareto & GMV Exposure
--    Identifies which states drive the largest share of late orders & GMV risk
-- ============================================================================
WITH state_stats AS (
    SELECT
        customer_state,
        COUNT(*)                                                                             AS total_orders,
        SUM(is_delayed)                                                                      AS delayed_orders,
        ROUND((100.0 * AVG(is_delayed))::NUMERIC, 2)                                         AS late_rate_pct,
        ROUND(SUM(total_price)::NUMERIC, 2)                                                  AS total_gmv,
        ROUND(SUM(CASE WHEN is_delayed = 1 THEN total_price ELSE 0 END)::NUMERIC, 2)         AS delayed_gmv,
        ROUND(AVG(CASE WHEN is_delayed = 1 THEN delay_days END)::NUMERIC, 2)                 AS avg_delay_days_when_late,
        ROUND(AVG(CASE WHEN is_delayed = 0 THEN review_score END)::NUMERIC, 3)               AS avg_score_ontime,
        ROUND(AVG(CASE WHEN is_delayed = 1 THEN review_score END)::NUMERIC, 3)               AS avg_score_delayed,
        ROUND(
            (100.0 * AVG(CASE WHEN is_delayed = 1 AND review_score = 1 THEN 1.0
                              WHEN is_delayed = 1 THEN 0.0 END))::NUMERIC,
            2
        )                                                                                    AS one_star_pct_when_late
    FROM order_master
    GROUP BY customer_state
)

SELECT
    customer_state,
    total_orders,
    delayed_orders,
    late_rate_pct,
    ROUND((100.0 * delayed_orders / SUM(delayed_orders) OVER ())::NUMERIC, 2)                AS share_of_all_delays_pct,
    ROUND(
        (100.0 * SUM(delayed_orders) OVER (
            ORDER BY delayed_orders DESC, customer_state ASC
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) / SUM(delayed_orders) OVER ())::NUMERIC,
        2
    )                                                                                        AS cum_delay_share_pct,
    delayed_gmv,
    avg_delay_days_when_late,
    avg_score_ontime,
    avg_score_delayed,
    ROUND((avg_score_delayed - avg_score_ontime)::NUMERIC, 3)                                AS naive_rating_gap,
    one_star_pct_when_late
FROM state_stats
ORDER BY delayed_orders DESC, customer_state ASC;


-- ============================================================================
-- 2. Top Product Categories by Delayed GMV & Rating Risk
--    (Filter to categories with >= 500 delivered orders for stability)
-- ============================================================================
WITH cat_stats AS (
    SELECT
        product_category_name_english                                                        AS category,
        COUNT(*)                                                                             AS total_orders,
        SUM(is_delayed)                                                                      AS delayed_orders,
        ROUND((100.0 * AVG(is_delayed))::NUMERIC, 2)                                         AS late_rate_pct,
        ROUND(SUM(CASE WHEN is_delayed = 1 THEN total_price ELSE 0 END)::NUMERIC, 2)         AS delayed_gmv,
        ROUND(AVG(CASE WHEN is_delayed = 0 THEN review_score END)::NUMERIC, 3)               AS avg_score_ontime,
        ROUND(AVG(CASE WHEN is_delayed = 1 THEN review_score END)::NUMERIC, 3)               AS avg_score_delayed,
        SUM(CASE WHEN is_delayed = 1 AND review_score = 1 THEN 1 ELSE 0 END)                 AS delayed_one_star_orders
    FROM order_master
    GROUP BY product_category_name_english
)

SELECT
    category,
    total_orders,
    delayed_orders,
    late_rate_pct,
    delayed_gmv,
    ROUND((avg_score_delayed - avg_score_ontime)::NUMERIC, 3)                                AS naive_rating_gap,
    delayed_one_star_orders
FROM cat_stats
WHERE total_orders >= 500
ORDER BY delayed_gmv DESC
LIMIT 15;


-- ============================================================================
-- 3. ETA Calibration Simulation (+1 Day vs. +2 Day Conservative Buffer)
--    Quantifies what share of late orders & delayed GMV sit just past Day 0
-- ============================================================================
WITH delayed_only AS (
    SELECT
        delay_days,
        total_price,
        review_score
    FROM order_master
    WHERE is_delayed = 1
)

SELECT
    COUNT(*)                                                                                 AS total_delayed_orders,
    ROUND(SUM(total_price)::NUMERIC, 2)                                                      AS total_delayed_gmv,
    SUM(CASE WHEN delay_days = 1 THEN 1 ELSE 0 END)                                          AS orders_late_1d,
    ROUND((100.0 * AVG(CASE WHEN delay_days = 1 THEN 1.0 ELSE 0.0 END))::NUMERIC, 2)         AS pct_delays_saved_by_1d_buffer,
    ROUND(SUM(CASE WHEN delay_days = 1 THEN total_price ELSE 0 END)::NUMERIC, 2)             AS gmv_saved_by_1d_buffer,
    SUM(CASE WHEN delay_days <= 2 THEN 1 ELSE 0 END)                                         AS orders_late_1_to_2d,
    ROUND((100.0 * AVG(CASE WHEN delay_days <= 2 THEN 1.0 ELSE 0.0 END))::NUMERIC, 2)        AS pct_delays_saved_by_2d_buffer,
    ROUND(SUM(CASE WHEN delay_days <= 2 THEN total_price ELSE 0 END)::NUMERIC, 2)            AS gmv_saved_by_2d_buffer,
    SUM(CASE WHEN delay_days <= 5 THEN 1 ELSE 0 END)                                         AS orders_late_1_to_5d,
    ROUND((100.0 * AVG(CASE WHEN delay_days <= 5 THEN 1.0 ELSE 0.0 END))::NUMERIC, 2)        AS pct_delays_within_5d_window
FROM delayed_only;
