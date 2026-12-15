-- Olist 数据质量检查
-- 前提：8张业务表已导入当前 MySQL 8.0 数据库。
-- 本文件仅做检查，不创建索引；索引请见“可选_索引优化.sql”。

SELECT 'orders' AS table_name, COUNT(*) AS row_count FROM orders
UNION ALL SELECT 'order_items', COUNT(*) FROM order_items
UNION ALL SELECT 'customers', COUNT(*) FROM customers
UNION ALL SELECT 'sellers', COUNT(*) FROM sellers
UNION ALL SELECT 'products', COUNT(*) FROM products
UNION ALL SELECT 'reviews', COUNT(*) FROM reviews
UNION ALL SELECT 'payments', COUNT(*) FROM payments
UNION ALL SELECT 'category_translation', COUNT(*) FROM category_translation;

-- 关键字段缺失情况
SELECT
    COUNT(*) AS total_rows,
    SUM(order_id IS NULL) AS missing_order_id,
    SUM(customer_id IS NULL) AS missing_customer_id,
    SUM(order_purchase_timestamp IS NULL) AS missing_purchase_time,
    SUM(order_delivered_carrier_date IS NULL) AS missing_carrier_time,
    SUM(order_delivered_customer_date IS NULL) AS missing_delivery_time,
    SUM(order_estimated_delivery_date IS NULL) AS missing_estimated_time
FROM orders;

SELECT
    COUNT(*) AS total_rows,
    SUM(order_id IS NULL) AS missing_order_id,
    SUM(product_id IS NULL) AS missing_product_id,
    SUM(seller_id IS NULL) AS missing_seller_id,
    SUM(price IS NULL) AS missing_price,
    SUM(freight_value IS NULL) AS missing_freight
FROM order_items;

SELECT
    COUNT(*) AS total_rows,
    SUM(customer_id IS NULL) AS missing_customer_id,
    SUM(customer_state IS NULL) AS missing_customer_state
FROM customers;

SELECT
    COUNT(*) AS total_rows,
    SUM(seller_id IS NULL) AS missing_seller_id,
    SUM(seller_state IS NULL) AS missing_seller_state
FROM sellers;

SELECT
    COUNT(*) AS total_rows,
    SUM(product_id IS NULL) AS missing_product_id,
    SUM(product_category_name IS NULL) AS missing_category
FROM products;

SELECT
    COUNT(*) AS total_rows,
    SUM(order_id IS NULL) AS missing_order_id,
    SUM(review_score IS NULL) AS missing_review_score
FROM reviews;

-- 主键/业务键重复检查
SELECT COUNT(*) AS duplicate_order_ids
FROM (SELECT order_id FROM orders GROUP BY order_id HAVING COUNT(*) > 1) x;

SELECT COUNT(*) AS duplicate_customer_ids
FROM (SELECT customer_id FROM customers GROUP BY customer_id HAVING COUNT(*) > 1) x;

SELECT COUNT(*) AS duplicate_seller_ids
FROM (SELECT seller_id FROM sellers GROUP BY seller_id HAVING COUNT(*) > 1) x;

SELECT COUNT(*) AS duplicate_product_ids
FROM (SELECT product_id FROM products GROUP BY product_id HAVING COUNT(*) > 1) x;

-- 关联完整性检查
SELECT COUNT(*) AS unmatched_customers
FROM orders o
LEFT JOIN customers c ON o.customer_id = c.customer_id
WHERE c.customer_id IS NULL;

SELECT COUNT(*) AS unmatched_order_items
FROM order_items i
LEFT JOIN orders o ON i.order_id = o.order_id
WHERE o.order_id IS NULL;

SELECT COUNT(*) AS unmatched_sellers
FROM order_items i
LEFT JOIN sellers s ON i.seller_id = s.seller_id
WHERE s.seller_id IS NULL;

SELECT COUNT(*) AS unmatched_products
FROM order_items i
LEFT JOIN products p ON i.product_id = p.product_id
WHERE p.product_id IS NULL;

SELECT COUNT(*) AS unmatched_reviews
FROM reviews r
LEFT JOIN orders o ON r.order_id = o.order_id
WHERE o.order_id IS NULL;
