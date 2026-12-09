-- Day 3 guided SQL practice

-- Exercise 1: Sales volume overview

SELECT
    COUNT(*) AS total_order_lines,
    COUNT(DISTINCT sales_order_id) AS total_orders,
    SUM(order_qty) AS total_units_sold
FROM analytics.sales_order_detail;

-- Exercise 2: Preliminary merchandise sales
-- Discounts apply at line grain. Tax and freight are excluded.
SELECT
    SUM(order_qty * unit_price) AS gross_sales,
    SUM(order_qty * unit_price * unit_price_discount)
        AS total_discounts,
    SUM(order_qty * unit_price * (1 - unit_price_discount))
        AS net_sales
FROM analytics.sales_order_detail;

-- Exercise 3: Top 10 products by units sold
SELECT
    p.product_id,
    p.name AS product_name,
    SUM(d.order_qty) AS total_units_sold
FROM analytics.sales_order_detail AS d
INNER JOIN analytics.product AS p
    ON d.product_id = p.product_id
GROUP BY p.product_id, p.name
ORDER BY total_units_sold DESC
LIMIT 10;

-- Exercise 4: Geographic sales performance
SELECT
    t.territory_id,
    t.name AS territory_name,
    COUNT(DISTINCT h.sales_order_id) AS total_orders,
    SUM(d.order_qty) AS total_units,
    ROUND(SUM(
        d.order_qty * d.unit_price
        * (1 - d.unit_price_discount)
    ), 2) AS preliminary_net_sales
FROM analytics.sales_order_header AS h
INNER JOIN analytics.sales_order_detail AS d
    ON h.sales_order_id = d.sales_order_id
INNER JOIN analytics.sales_territory AS t
    ON h.territory_id = t.territory_id
GROUP BY t.territory_id, t.name
ORDER BY preliminary_net_sales DESC;

-- Exercise 5: Monthly sales trends
SELECT
    DATE_TRUNC('month', h.order_date)::date
        AS sales_month,
    COUNT(DISTINCT h.sales_order_id) AS total_orders,
    SUM(d.order_qty) AS total_units,
    ROUND(SUM(
        d.order_qty * d.unit_price
        * (1 - d.unit_price_discount)
    ), 2) AS preliminary_net_sales
FROM analytics.sales_order_header AS h
INNER JOIN analytics.sales_order_detail AS d
    ON h.sales_order_id = d.sales_order_id
GROUP BY DATE_TRUNC('month', h.order_date)::date
ORDER BY sales_month;

-- Exercise 6: Customers with at least 5 orders
SELECT
    customer_id,
    COUNT(*) AS total_orders
FROM analytics.sales_order_header
GROUP BY customer_id
HAVING COUNT(*) >= 5
ORDER BY total_orders DESC;

-- Exercise 7: Customer purchase frequency segments
-- Starting from order headers gives segments for purchasing customers.
WITH customer_orders AS (
    SELECT
        customer_id,
        COUNT(*) AS total_orders
    FROM analytics.sales_order_header
    GROUP BY customer_id
)
SELECT
    customer_id,
    total_orders,
    CASE
        WHEN total_orders = 1 THEN 'One-time'
        WHEN total_orders BETWEEN 2 AND 4 THEN 'Repeat'
        ELSE 'Frequent'
    END AS customer_segment
FROM customer_orders
ORDER BY total_orders DESC;

-- Summarize customer purchase frequency segments
WITH customer_orders AS (
    SELECT
        customer_id,
        COUNT(*) AS total_orders
    FROM analytics.sales_order_header
    GROUP BY customer_id
),
customer_segments AS (
    SELECT
        customer_id,
        total_orders,
        CASE
            WHEN total_orders = 1 THEN 'One-time'
            WHEN total_orders BETWEEN 2 AND 4 THEN 'Repeat'
            ELSE 'Frequent'
        END AS customer_segment
    FROM customer_orders
)
SELECT
    customer_segment,
    COUNT(*) AS total_customers,
    SUM(total_orders) AS total_orders
FROM customer_segments
GROUP BY customer_segment
ORDER BY total_customers DESC;


-- Exercise 8: Rank products within categories
-- The partition restarts the ranking for each category. Ties share a rank.
-- In the guided variation, removing PARTITION BY gives an overall ranking.
WITH product_sales AS (
    SELECT
        c.name AS category_name,
        p.product_id,
        p.name AS product_name,
        SUM(d.order_qty) AS total_units
    FROM analytics.sales_order_detail AS d
    INNER JOIN analytics.product AS p
        ON d.product_id = p.product_id
    INNER JOIN analytics.product_subcategory AS s
        ON p.product_subcategory_id =
           s.product_subcategory_id
    INNER JOIN analytics.product_category AS c
        ON s.product_category_id =
           c.product_category_id
    GROUP BY c.name, p.product_id, p.name
)
SELECT
    category_name,
    product_name,
    total_units,
    DENSE_RANK() OVER (
        PARTITION BY category_name
        ORDER BY total_units DESC
    ) AS category_rank
FROM product_sales
ORDER BY category_name, category_rank, product_name;
