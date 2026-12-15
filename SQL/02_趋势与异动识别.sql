-- 模块二：趋势与异动识别
-- LAG 按月份排序，比较上一条有记录月份；若中间缺月，不代表上一自然月。
-- 延迟率变化使用百分点（pp），其他变化按指标定义展示。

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
),
monthly_data AS (
    SELECT
        DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m') AS order_month,
        COUNT(*) AS total_orders,
        SUM(i.order_amount) AS total_amount,
        AVG(i.order_amount) AS avg_order_amount,
        AVG(CASE
            WHEN o.order_status = 'delivered'
             AND o.order_delivered_customer_date IS NOT NULL
            THEN TIMESTAMPDIFF(SECOND, o.order_purchase_timestamp,
                               o.order_delivered_customer_date) / 86400
        END) AS avg_delivery_days,
        SUM(CASE
            WHEN o.order_status = 'delivered'
             AND o.order_delivered_customer_date IS NOT NULL
             AND o.order_estimated_delivery_date IS NOT NULL
             AND o.order_delivered_customer_date > o.order_estimated_delivery_date
            THEN 1 ELSE 0 END
        ) / NULLIF(SUM(CASE
            WHEN o.order_status = 'delivered'
             AND o.order_delivered_customer_date IS NOT NULL
             AND o.order_estimated_delivery_date IS NOT NULL
            THEN 1 ELSE 0 END
        ), 0) AS delay_rate,
        AVG(r.avg_score) AS avg_review_score
    FROM orders o
    LEFT JOIN item_amount i ON o.order_id = i.order_id
    LEFT JOIN review_score r ON o.order_id = r.order_id
    GROUP BY DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m')
),
trend_data AS (
    SELECT
        *,
        LAG(total_orders) OVER (ORDER BY order_month) AS prev_orders,
        LAG(total_amount) OVER (ORDER BY order_month) AS prev_amount,
        LAG(avg_delivery_days) OVER (ORDER BY order_month) AS prev_delivery_days,
        LAG(delay_rate) OVER (ORDER BY order_month) AS prev_delay_rate,
        LAG(avg_review_score) OVER (ORDER BY order_month) AS prev_review_score
    FROM monthly_data
)
SELECT
    order_month,
    total_orders,
    ROUND((total_orders - prev_orders) / NULLIF(prev_orders, 0) * 100, 2) AS orders_mom_pct,
    ROUND(total_amount, 2) AS total_amount,
    ROUND((total_amount - prev_amount) / NULLIF(prev_amount, 0) * 100, 2) AS amount_mom_pct,
    ROUND(avg_delivery_days, 2) AS avg_delivery_days,
    ROUND(avg_delivery_days - prev_delivery_days, 2) AS delivery_days_change,
    ROUND(delay_rate * 100, 2) AS delay_rate_pct,
    ROUND((delay_rate - prev_delay_rate) * 100, 2) AS delay_rate_change_pp,
    ROUND(avg_review_score, 2) AS avg_review_score,
    ROUND(avg_review_score - prev_review_score, 2) AS review_score_change
FROM trend_data
WHERE total_orders >= 500
ORDER BY order_month;
