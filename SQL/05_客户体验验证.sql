-- 模块五：客户体验验证
-- 先按订单聚合评价，避免同一订单多条评价造成重复。
-- 低分定义为1—2分；未评价订单不纳入评分均值和低分率。
-- 结果描述延迟与评分之间的关联，不用于证明因果关系。

WITH order_reviews AS (
    SELECT order_id, AVG(review_score) AS avg_review_score
    FROM reviews
    WHERE review_score BETWEEN 1 AND 5
    GROUP BY order_id
),
order_experience AS (
    SELECT
        o.order_id,
        CASE
            WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date
            THEN '延迟交付'
            ELSE '准时交付'
        END AS delivery_status,
        r.avg_review_score
    FROM orders o
    LEFT JOIN order_reviews r ON o.order_id = r.order_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
      AND o.order_estimated_delivery_date IS NOT NULL
)
SELECT
    delivery_status,
    COUNT(*) AS eligible_orders,
    COUNT(avg_review_score) AS reviewed_orders,
    ROUND(COUNT(avg_review_score) / COUNT(*) * 100, 2) AS review_coverage_pct,
    ROUND(AVG(avg_review_score), 2) AS avg_review_score,
    SUM(CASE WHEN avg_review_score <= 2 THEN 1 ELSE 0 END) AS low_score_orders,
    ROUND(
        SUM(CASE WHEN avg_review_score <= 2 THEN 1 ELSE 0 END)
        / NULLIF(COUNT(avg_review_score), 0) * 100,
        2
    ) AS low_score_rate_pct
FROM order_experience
GROUP BY delivery_status
ORDER BY delivery_status;
