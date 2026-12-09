-- Day 3 exploratory summaries. Amounts use source price units.
-- Merchandise sales = quantity * unit price * (1 - unit price discount).
-- Order dates drive the reporting period. These are preliminary sales measures.

-- Year coverage and sales. Inspect the date bounds before comparing annual totals.
SELECT
    EXTRACT(YEAR FROM h.order_date)::integer AS order_year,
    MIN(h.order_date)::date AS first_order_date,
    MAX(h.order_date)::date AS last_order_date,
    COUNT(DISTINCT DATE_TRUNC('month', h.order_date)) AS observed_months,
    COUNT(DISTINCT h.sales_order_id) AS orders,
    SUM(d.order_qty) AS units,
    ROUND(SUM(d.order_qty * d.unit_price * (1 - d.unit_price_discount)), 2)
        AS preliminary_net_sales
FROM analytics.sales_order_header AS h
JOIN analytics.sales_order_detail AS d USING (sales_order_id)
GROUP BY order_year
ORDER BY order_year;

-- Quarterly coverage and sales. The first observed quarter is partial.
SELECT
    DATE_TRUNC('quarter', h.order_date)::date AS quarter_start,
    COUNT(DISTINCT h.sales_order_id) AS orders,
    SUM(d.order_qty) AS units,
    ROUND(SUM(d.order_qty * d.unit_price * (1 - d.unit_price_discount)), 2)
        AS preliminary_net_sales
FROM analytics.sales_order_header AS h
JOIN analytics.sales_order_detail AS d USING (sales_order_id)
GROUP BY quarter_start
ORDER BY quarter_start;

-- Category sales. LEFT JOIN preserves merchandise with no classification.
SELECT
    COALESCE(c.name, 'Uncategorized') AS category_name,
    COUNT(DISTINCT d.product_id) AS products_sold,
    SUM(d.order_qty) AS units,
    ROUND(SUM(d.order_qty * d.unit_price * (1 - d.unit_price_discount)), 2)
        AS preliminary_net_sales
FROM analytics.sales_order_detail AS d
JOIN analytics.product AS p USING (product_id)
LEFT JOIN analytics.product_subcategory AS s USING (product_subcategory_id)
LEFT JOIN analytics.product_category AS c USING (product_category_id)
GROUP BY c.product_category_id, c.name
ORDER BY preliminary_net_sales DESC, category_name;

-- Highest-selling products by preliminary net sales. Keep units beside sales.
SELECT
    p.product_id,
    p.name AS product_name,
    SUM(d.order_qty) AS units,
    ROUND(SUM(d.order_qty * d.unit_price * (1 - d.unit_price_discount)), 2)
        AS preliminary_net_sales
FROM analytics.sales_order_detail AS d
JOIN analytics.product AS p USING (product_id)
GROUP BY p.product_id, p.name
ORDER BY SUM(d.order_qty * d.unit_price * (1 - d.unit_price_discount)) DESC, p.product_id
LIMIT 10;

-- Territory summaries use the order territory and retain an unknown bucket.
SELECT
    h.territory_id,
    COALESCE(t.name, 'Unknown') AS territory_name,
    COUNT(DISTINCT h.sales_order_id) AS orders,
    SUM(d.order_qty) AS units,
    ROUND(SUM(d.order_qty * d.unit_price * (1 - d.unit_price_discount)), 2)
        AS preliminary_net_sales
FROM analytics.sales_order_header AS h
JOIN analytics.sales_order_detail AS d USING (sales_order_id)
LEFT JOIN analytics.sales_territory AS t USING (territory_id)
GROUP BY h.territory_id, t.name
ORDER BY preliminary_net_sales DESC, h.territory_id;

-- Account type is separate from purchase frequency and online channel.
-- Start with all accounts and aggregate lines to order grain before joining.
WITH order_sales AS (
    SELECT
        h.sales_order_id,
        h.customer_id,
        SUM(d.order_qty) AS units,
        SUM(d.order_qty * d.unit_price * (1 - d.unit_price_discount)) AS net_sales
    FROM analytics.sales_order_header AS h
    JOIN analytics.sales_order_detail AS d USING (sales_order_id)
    GROUP BY h.sales_order_id, h.customer_id
), account_sales AS (
    SELECT
        c.customer_id,
        CASE
            WHEN c.store_id IS NOT NULL THEN 'Store-associated'
            WHEN c.person_id IS NOT NULL THEN 'Person-only'
            ELSE 'Unknown'
        END AS account_type,
        COUNT(o.sales_order_id) AS orders,
        COALESCE(SUM(o.units), 0) AS units,
        COALESCE(SUM(o.net_sales), 0) AS net_sales
    FROM analytics.customer AS c
    LEFT JOIN order_sales AS o USING (customer_id)
    GROUP BY c.customer_id, c.store_id, c.person_id
)
SELECT
    account_type,
    COUNT(*) AS accounts,
    COUNT(*) FILTER (WHERE orders > 0) AS purchasing_accounts,
    SUM(orders) AS orders,
    SUM(units) AS units,
    ROUND(SUM(net_sales), 2) AS preliminary_net_sales
FROM account_sales
GROUP BY account_type
ORDER BY preliminary_net_sales DESC, account_type;
