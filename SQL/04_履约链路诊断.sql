-- 模块四：履约链路诊断
-- 商家处理阶段：下单至交承运人。
-- 物流配送阶段：交承运人至客户收货。
-- 仅纳入已送达且链路时间戳完整、先后顺序有效的订单。

-- 平台整体：2018年2月、3月
WITH delivery_data AS (
    SELECT
        DATE_FORMAT(order_purchase_timestamp, '%Y-%m') AS order_month,
        TIMESTAMPDIFF(SECOND, order_purchase_timestamp,
                      order_delivered_carrier_date) / 86400 AS processing_days,
        TIMESTAMPDIFF(SECOND, order_delivered_carrier_date,
                      order_delivered_customer_date) / 86400 AS shipping_days,
        TIMESTAMPDIFF(SECOND, order_purchase_timestamp,
                      order_delivered_customer_date) / 86400 AS total_days
    FROM orders
    WHERE order_status = 'delivered'
      AND order_delivered_carrier_date IS NOT NULL
      AND order_delivered_customer_date IS NOT NULL
      AND order_delivered_carrier_date >= order_purchase_timestamp
      AND order_delivered_customer_date >= order_delivered_carrier_date
      AND order_purchase_timestamp >= '2018-02-01'
      AND order_purchase_timestamp <  '2018-04-01'
)
SELECT
    order_month,
    COUNT(*) AS valid_chain_orders,
    ROUND(AVG(processing_days), 2) AS avg_processing_days,
    ROUND(AVG(shipping_days), 2) AS avg_shipping_days,
    ROUND(AVG(total_days), 2) AS avg_total_days
FROM delivery_data
GROUP BY order_month
ORDER BY order_month;

-- 重点地区 RJ 与 SP：延迟率与各阶段时长
SELECT
    DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m') AS order_month,
    c.customer_state,
    COUNT(*) AS valid_chain_orders,
    SUM(o.order_delivered_customer_date > o.order_estimated_delivery_date) AS delayed_orders,
    ROUND(AVG(o.order_delivered_customer_date > o.order_estimated_delivery_date) * 100, 2) AS delay_rate_pct,
    ROUND(AVG(TIMESTAMPDIFF(SECOND, o.order_purchase_timestamp,
                            o.order_delivered_carrier_date) / 86400), 2) AS avg_processing_days,
    ROUND(AVG(TIMESTAMPDIFF(SECOND, o.order_delivered_carrier_date,
                            o.order_delivered_customer_date) / 86400), 2) AS avg_shipping_days,
    ROUND(AVG(TIMESTAMPDIFF(SECOND, o.order_purchase_timestamp,
                            o.order_delivered_customer_date) / 86400), 2) AS avg_total_days
FROM orders o
JOIN customers c ON o.customer_id = c.customer_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_carrier_date IS NOT NULL
  AND o.order_delivered_customer_date IS NOT NULL
  AND o.order_estimated_delivery_date IS NOT NULL
  AND o.order_delivered_carrier_date >= o.order_purchase_timestamp
  AND o.order_delivered_customer_date >= o.order_delivered_carrier_date
  AND o.order_purchase_timestamp >= '2018-02-01'
  AND o.order_purchase_timestamp <  '2018-04-01'
  AND c.customer_state IN ('RJ', 'SP')
GROUP BY DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m'), c.customer_state
ORDER BY order_month, c.customer_state;
