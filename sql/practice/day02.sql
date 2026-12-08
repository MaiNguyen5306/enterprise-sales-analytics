-- Day 2 guided SQL practice
-- Database adventureworks_analytics, schema analytics.

-- Confirm the active connection before running the exercises.
SELECT current_database(), current_user;

-- 1. Preview the product table with SELECT and LIMIT
-- Without ORDER BY, PostgreSQL can return any ten rows.
SELECT *
FROM analytics.product
LIMIT 10;


-- 2. Select specific product columns
SELECT
    product_id,
    name,
    list_price
FROM analytics.product;

-- 3. Filter products by list price with WHERE
SELECT
    product_id,
    name,
    list_price
FROM analytics.product
WHERE list_price > 1000;

-- 4. Rank products by list price with ORDER BY and LIMIT
-- Products with equal prices can appear in any order.
SELECT
    product_id,
    name,
    list_price
FROM analytics.product
ORDER BY list_price DESC
LIMIT 10;

-- 5. List distinct territory IDs recorded on orders
SELECT DISTINCT territory_id
FROM analytics.sales_order_header
ORDER BY territory_id;

-- 6. Count order lines, distinct orders, and purchasing customers
-- An order can contain several lines. Count purchasing customers from order headers.
SELECT
    COUNT(*) AS total_order_lines,
    COUNT(DISTINCT sales_order_id) AS total_orders
FROM analytics.sales_order_detail;

SELECT
    COUNT(DISTINCT customer_id) AS unique_customers
FROM analytics.sales_order_header;

-- 7. Join order lines to products with INNER JOIN
-- gross_sales is the line quantity times unit price before discounts.
SELECT
    d.sales_order_id,
    p.name AS product_name,
    d.order_qty,
    d.unit_price,
    d.order_qty * d.unit_price AS gross_sales
FROM analytics.sales_order_detail AS d
INNER JOIN analytics.product AS p
    ON d.product_id = p.product_id
LIMIT 20;

-- 8. Keep all customers with LEFT JOIN
-- Customers with multiple orders contribute multiple rows.
SELECT
    c.customer_id,
    h.sales_order_id,
    h.order_date
FROM analytics.customer AS c
LEFT JOIN analytics.sales_order_header AS h
    ON c.customer_id = h.customer_id
LIMIT 20;

-- A NULL order ID identifies a customer without a recorded order.
SELECT
    c.customer_id,
    h.sales_order_id
FROM analytics.customer AS c
LEFT JOIN analytics.sales_order_header AS h
    ON c.customer_id = h.customer_id
WHERE h.sales_order_id IS NULL;

SELECT
    COUNT(*) AS customers_without_orders
FROM analytics.customer AS c
LEFT JOIN analytics.sales_order_header AS h
    ON c.customer_id = h.customer_id
WHERE h.sales_order_id IS NULL;
