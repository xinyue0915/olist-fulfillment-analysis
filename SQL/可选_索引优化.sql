-- 可选索引优化：仅在确认不存在同名/等价索引时执行。
-- MySQL 8.0 对 CREATE INDEX 不支持通用 IF NOT EXISTS。
-- 原表中 ID 字段若为 TEXT，需使用前缀索引；执行前可用 SHOW INDEX FROM 表名 检查。
-- 若索引已存在，请跳过对应语句，不要重复执行。

CREATE INDEX idx_orders_purchase_time
ON orders(order_purchase_timestamp);

CREATE INDEX idx_orders_customer_prefix
ON orders(customer_id(32));

CREATE INDEX idx_items_order_seller_prefix
ON order_items(order_id(32), seller_id(32));

CREATE INDEX idx_items_product_prefix
ON order_items(product_id(32));

CREATE INDEX idx_reviews_order_prefix
ON reviews(order_id(32));

-- 如需核对索引：
-- SHOW INDEX FROM orders;
-- SHOW INDEX FROM order_items;
-- SHOW INDEX FROM reviews;
