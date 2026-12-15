-- 模块三：异动归因分析
-- 3.1 对延迟率变化进行地区内部变化/地区订单结构变化的对称分解。
-- 3.2 按地区、品类、卖家及地区×卖家下钻。
-- 统一延迟率分母：已送达且实际送达、预计送达时间均有效的订单。
-- customer_state 表示客户收货州（配送目的地），不是卖家所在地。
-- 品类/卖家维度为关联维度，相关订单量不可跨类别直接加总为平台订单量。

-- =========================================================
-- 3.1 地区贡献拆解：2018-01分别对比2018-02和2018-03
-- 使用同一对比期内两个月均有有效订单的地区，确保地区集合一致。
-- 对称分解：
-- 内部贡献 = Σ[(w_a+w_b)/2 * (r_b-r_a)]
-- 结构贡献 = Σ[(r_a+r_b)/2 * (w_b-w_a)]
-- 两项之和等于共同地区集合上的整体延迟率变化。
-- 如共同地区集合不覆盖全部州，结果对应共同地区样本，不应冒充全平台总变化。

WITH state_month AS (
    SELECT
        DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m') AS order_month,
        c.customer_state,
        COUNT(*) AS delivered_orders,
        SUM(CASE WHEN o.order_delivered_customer_date >
                      o.order_estimated_delivery_date
                 THEN 1 ELSE 0 END) AS delayed_orders
    FROM orders o
    JOIN customers c ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
      AND o.order_estimated_delivery_date IS NOT NULL
      AND o.order_purchase_timestamp >= '2018-01-01'
      AND o.order_purchase_timestamp <  '2018-04-01'
    GROUP BY DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m'),
             c.customer_state
),
pairs AS (
    SELECT '2018-01' AS month_a, '2018-02' AS month_b
    UNION ALL
    SELECT '2018-01', '2018-03'
),
pair_state AS (
    SELECT
        p.month_a,
        p.month_b,
        a.customer_state,
        a.delivered_orders AS orders_a,
        a.delayed_orders AS delayed_a,
        b.delivered_orders AS orders_b,
        b.delayed_orders AS delayed_b
    FROM pairs p
    JOIN state_month a
      ON a.order_month = p.month_a
    JOIN state_month b
      ON b.order_month = p.month_b
     AND b.customer_state = a.customer_state
),
weighted AS (
    SELECT
        *,
        orders_a / SUM(orders_a) OVER (PARTITION BY month_a, month_b) AS weight_a,
        orders_b / SUM(orders_b) OVER (PARTITION BY month_a, month_b) AS weight_b,
        delayed_a / orders_a AS rate_a,
        delayed_b / orders_b AS rate_b
    FROM pair_state
),
decomposition AS (
    SELECT
        month_a,
        month_b,
        SUM(weight_a * rate_a) AS overall_rate_a,
        SUM(weight_b * rate_b) AS overall_rate_b,
        SUM((weight_a + weight_b) / 2 * (rate_b - rate_a)) AS within_rate_contribution,
        SUM((rate_a + rate_b) / 2 * (weight_b - weight_a)) AS mix_contribution,
        COUNT(*) AS common_state_count
    FROM weighted
    GROUP BY month_a, month_b
)
SELECT
    month_a,
    month_b,
    common_state_count,
    ROUND(overall_rate_a * 100, 3) AS rate_a_pct,
    ROUND(overall_rate_b * 100, 3) AS rate_b_pct,
    ROUND((overall_rate_b - overall_rate_a) * 100, 3) AS total_change_pp,
    ROUND(within_rate_contribution * 100, 3) AS within_rate_contribution_pp,
    ROUND(mix_contribution * 100, 3) AS region_mix_contribution_pp,
    ROUND(((within_rate_contribution + mix_contribution)
           - (overall_rate_b - overall_rate_a)) * 100, 6) AS reconciliation_error_pp
FROM decomposition
ORDER BY month_b;

-- =========================================================
-- 3.2A 地区维度：2月、3月各收货州表现（样本量阈值仅用于展示）
SELECT
    DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m') AS order_month,
    c.customer_state,
    COUNT(*) AS delivered_orders,
    SUM(o.order_delivered_customer_date > o.order_estimated_delivery_date) AS delayed_orders,
    ROUND(AVG(o.order_delivered_customer_date > o.order_estimated_delivery_date) * 100, 2) AS delay_rate_pct
FROM orders o
JOIN customers c ON o.customer_id = c.customer_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
  AND o.order_estimated_delivery_date IS NOT NULL
  AND o.order_purchase_timestamp >= '2018-02-01'
  AND o.order_purchase_timestamp <  '2018-04-01'
GROUP BY DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m'), c.customer_state
HAVING COUNT(*) >= 30
ORDER BY order_month, delayed_orders DESC;

-- 3.2B 品类维度：订单涉及多个品类时，每个订单在每个品类中计一次。
WITH order_category AS (
    SELECT DISTINCT oi.order_id, p.product_category_name
    FROM order_items oi
    JOIN products p ON oi.product_id = p.product_id
),
category_data AS (
    SELECT
        oc.order_id,
        COALESCE(ct.product_category_name_english,
                 oc.product_category_name, 'unknown') AS category
    FROM order_category oc
    LEFT JOIN category_translation ct
      ON oc.product_category_name = ct.product_category_name
)
SELECT
    DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m') AS order_month,
    cd.category,
    COUNT(*) AS category_involved_orders,
    SUM(o.order_delivered_customer_date > o.order_estimated_delivery_date) AS delayed_orders,
    ROUND(AVG(o.order_delivered_customer_date > o.order_estimated_delivery_date) * 100, 2) AS delay_rate_pct
FROM orders o
JOIN category_data cd ON o.order_id = cd.order_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
  AND o.order_estimated_delivery_date IS NOT NULL
  AND o.order_purchase_timestamp >= '2018-02-01'
  AND o.order_purchase_timestamp <  '2018-04-01'
GROUP BY DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m'), cd.category
HAVING COUNT(*) >= 30
ORDER BY order_month, delayed_orders DESC;

-- 3.2C 卖家维度：先构建订单-卖家唯一组合。
-- 指标口径是“涉及该卖家的订单”，一单多卖家会分别计入多个卖家。
DROP TEMPORARY TABLE IF EXISTS target_orders;
DROP TEMPORARY TABLE IF EXISTS target_sellers;

CREATE TEMPORARY TABLE target_orders AS
SELECT
    order_id,
    DATE_FORMAT(order_purchase_timestamp, '%Y-%m') AS order_month,
    CASE WHEN order_delivered_customer_date > order_estimated_delivery_date
         THEN 1 ELSE 0 END AS is_delayed,
    TIMESTAMPDIFF(SECOND, order_purchase_timestamp,
                  order_delivered_customer_date) / 86400 AS delivery_days
FROM orders
WHERE order_status = 'delivered'
  AND order_delivered_customer_date IS NOT NULL
  AND order_estimated_delivery_date IS NOT NULL
  AND order_purchase_timestamp >= '2018-02-01'
  AND order_purchase_timestamp <  '2018-04-01';

CREATE TEMPORARY TABLE target_sellers AS
SELECT DISTINCT order_id, seller_id
FROM order_items
WHERE order_id IN (SELECT order_id FROM target_orders);

-- 各月延迟订单量排名前10的卖家（至少10笔涉及订单）
WITH seller_data AS (
    SELECT
        t.order_month,
        s.seller_id,
        sl.seller_state,
        COUNT(*) AS seller_involved_orders,
        SUM(t.is_delayed) AS delayed_orders,
        ROUND(AVG(t.is_delayed) * 100, 2) AS delay_rate_pct,
        ROUND(AVG(t.delivery_days), 2) AS avg_delivery_days
    FROM target_sellers s
    JOIN target_orders t ON s.order_id = t.order_id
    JOIN sellers sl ON s.seller_id = sl.seller_id
    GROUP BY t.order_month, s.seller_id, sl.seller_state
    HAVING COUNT(*) >= 10
),
ranked_data AS (
    SELECT *,
        ROW_NUMBER() OVER (
            PARTITION BY order_month
            ORDER BY delayed_orders DESC
        ) AS rn
    FROM seller_data
)
SELECT *
FROM ranked_data
WHERE rn <= 10
ORDER BY order_month, delayed_orders DESC;

-- 2月至3月均至少10笔涉及订单的卖家，比较延迟率变化
WITH seller_data AS (
    SELECT
        s.seller_id,
        sl.seller_state,
        COUNT(CASE WHEN t.order_month = '2018-02' THEN 1 END) AS feb_orders,
        SUM(CASE WHEN t.order_month = '2018-02' THEN t.is_delayed ELSE 0 END) AS feb_delayed,
        COUNT(CASE WHEN t.order_month = '2018-03' THEN 1 END) AS mar_orders,
        SUM(CASE WHEN t.order_month = '2018-03' THEN t.is_delayed ELSE 0 END) AS mar_delayed
    FROM target_sellers s
    JOIN target_orders t ON s.order_id = t.order_id
    JOIN sellers sl ON s.seller_id = sl.seller_id
    GROUP BY s.seller_id, sl.seller_state
    HAVING COUNT(CASE WHEN t.order_month = '2018-02' THEN 1 END) >= 10
       AND COUNT(CASE WHEN t.order_month = '2018-03' THEN 1 END) >= 10
)
SELECT
    seller_id,
    seller_state,
    feb_orders,
    feb_delayed,
    mar_orders,
    mar_delayed,
    ROUND(feb_delayed / feb_orders * 100, 2) AS feb_delay_rate_pct,
    ROUND(mar_delayed / mar_orders * 100, 2) AS mar_delay_rate_pct,
    ROUND((mar_delayed / mar_orders - feb_delayed / feb_orders) * 100, 2) AS delay_rate_change_pp
FROM seller_data
ORDER BY delay_rate_change_pp DESC
LIMIT 10;

-- 3.2D 地区×卖家：用于观察同一卖家在不同收货州的差异。
-- 仍为 seller-involved orders 口径；不等于平台唯一订单数。
SELECT
    t.order_month,
    s.seller_id,
    sl.seller_state,
    c.customer_state,
    COUNT(*) AS seller_involved_orders,
    SUM(t.is_delayed) AS delayed_orders,
    ROUND(AVG(t.is_delayed) * 100, 2) AS delay_rate_pct,
    ROUND(AVG(t.delivery_days), 2) AS avg_delivery_days
FROM target_sellers s
JOIN target_orders t ON s.order_id = t.order_id
JOIN sellers sl ON s.seller_id = sl.seller_id
JOIN orders o ON t.order_id = o.order_id
JOIN customers c ON o.customer_id = c.customer_id
GROUP BY t.order_month, s.seller_id, sl.seller_state, c.customer_state
HAVING COUNT(*) >= 10
ORDER BY t.order_month, delayed_orders DESC;
