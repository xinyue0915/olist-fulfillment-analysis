-- 模块一：核心指标体系
-- 商品交易金额 = SUM(order_items.price)，不含运费，不代表平台利润或平台收入。
-- 评价先按订单聚合，避免 reviews 一对多关联放大订单行数。

WITH item_amount AS (
    SELECT order_id, SUM(price) AS order_amount
    FROM order_items
    GROUP BY order_id
),
review_score AS (
    SELECT order_id, AVG(review_score) AS avg_score
    FROM reviews
    WHERE review_score BETWEEN 1 AND 5
    GROUP BY order_id
)
SELECT
    COUNT(o.order_id) AS total_orders,
    ROUND(SUM(i.order_amount), 2) AS total_amount,
    ROUND(AVG(i.order_amount), 2) AS avg_order_amount,
    ROUND(AVG(
        CASE
            WHEN o.order_status = 'delivered'
             AND o.order_delivered_customer_date IS NOT NULL
            THEN TIMESTAMPDIFF(SECOND, o.order_purchase_timestamp,
                               o.order_delivered_customer_date) / 86400
        END
    ), 2) AS avg_delivery_days,
    ROUND(
        SUM(CASE
            WHEN o.order_status = 'delivered'
             AND o.order_delivered_customer_date IS NOT NULL
             AND o.order_estimated_delivery_date IS NOT NULL
             AND o.order_delivered_customer_date > o.order_estimated_delivery_date
            THEN 1 ELSE 0 END
        ) /
        NULLIF(SUM(CASE
            WHEN o.order_status = 'delivered'
             AND o.order_delivered_customer_date IS NOT NULL
             AND o.order_estimated_delivery_date IS NOT NULL
            THEN 1 ELSE 0 END
        ), 0) * 100,
    2) AS delay_rate_pct,
    ROUND(AVG(r.avg_score), 2) AS avg_review_score
FROM orders o
LEFT JOIN item_amount i ON o.order_id = i.order_id
LEFT JOIN review_score r ON o.order_id = r.order_id;
