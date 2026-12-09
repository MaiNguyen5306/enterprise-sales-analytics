-- Day 4 guided SQL practice: KPI calculations and validation
-- Monetary expressions use source monetary units.
-- Exercise 1: Revenue reconciliation

WITH line_totals AS (
    SELECT
        sales_order_id,
        SUM(
            order_qty * unit_price
            * (1 - unit_price_discount)
        ) AS calculated_subtotal
    FROM analytics.sales_order_detail
    GROUP BY sales_order_id
)
SELECT
    ROUND(SUM(h.subtotal), 2)
        AS source_subtotal,
    ROUND(SUM(l.calculated_subtotal), 2)
        AS calculated_subtotal,
    SUM(h.subtotal)
        - SUM(l.calculated_subtotal)
        AS difference
FROM analytics.sales_order_header AS h
INNER JOIN line_totals AS l
    ON h.sales_order_id = l.sales_order_id;

-- Exercise 2: Overall average order value
SELECT
    COUNT(DISTINCT sales_order_id) AS total_orders,
    ROUND(SUM(
        order_qty * unit_price
        * (1 - unit_price_discount)
    ), 2) AS net_sales,
    ROUND(
        SUM(order_qty * unit_price
            * (1 - unit_price_discount))
        / COUNT(DISTINCT sales_order_id), 2
    ) AS average_order_value
FROM analytics.sales_order_detail;

-- Average order value by territory
SELECT
    t.name AS territory_name,
    COUNT(DISTINCT h.sales_order_id) AS total_orders,
    ROUND(SUM(
        d.order_qty * d.unit_price
        * (1 - d.unit_price_discount)
    ), 2) AS net_sales,
    ROUND(
        SUM(d.order_qty * d.unit_price
            * (1 - d.unit_price_discount))
        / COUNT(DISTINCT h.sales_order_id), 2
    ) AS average_order_value
FROM analytics.sales_order_detail AS d
INNER JOIN analytics.sales_order_header AS h
    ON d.sales_order_id = h.sales_order_id
INNER JOIN analytics.sales_territory AS t
    ON h.territory_id = t.territory_id
GROUP BY t.territory_id, t.name
ORDER BY average_order_value DESC;

-- Exercise 3A: Inspect historical product costs
SELECT
    product_id,
    start_date,
    end_date,
    standard_cost
FROM analytics.product_cost_history
ORDER BY product_id, start_date
LIMIT 20;

-- Exercise 3B: Match sales with effective historical costs
SELECT
    d.sales_order_id,
    d.product_id,
    p.name AS product_name,
    h.order_date,
    d.order_qty,
    d.unit_price,
    c.standard_cost,
    d.order_qty * c.standard_cost AS estimated_cogs
FROM analytics.sales_order_detail AS d
INNER JOIN analytics.sales_order_header AS h
    ON d.sales_order_id = h.sales_order_id
INNER JOIN analytics.product AS p
    ON d.product_id = p.product_id
LEFT JOIN analytics.product_cost_history AS c
    ON d.product_id = c.product_id
    AND h.order_date >= c.start_date
    AND (
        h.order_date <= c.end_date
        OR c.end_date IS NULL
    )
LIMIT 20;

-- Exercise 4: Historical cost coverage
WITH cost_matching AS (
    SELECT
        d.sales_order_id,
        d.sales_order_detail_id,
        d.order_qty * d.unit_price
            * (1 - d.unit_price_discount) AS net_sales,
        c.standard_cost
    FROM analytics.sales_order_detail AS d
    INNER JOIN analytics.sales_order_header AS h
        ON d.sales_order_id = h.sales_order_id
    LEFT JOIN analytics.product_cost_history AS c
        ON d.product_id = c.product_id
        AND h.order_date >= c.start_date
        AND (
            h.order_date <= c.end_date
            OR c.end_date IS NULL
        )
)
SELECT
    COUNT(*) AS total_lines,
    COUNT(standard_cost) AS matched_lines,
    COUNT(*) - COUNT(standard_cost) AS unmatched_lines,
    ROUND(
        100.0 * COUNT(standard_cost) / COUNT(*), 4
    ) AS cost_coverage_pct,
    ROUND(SUM(
        CASE
            WHEN standard_cost IS NULL THEN net_sales
            ELSE 0
        END
    ), 2) AS sales_without_cost
FROM cost_matching;

-- Exercise 5: Estimated profitability
WITH sales_costs AS (
    SELECT
        d.sales_order_id,
        d.order_qty * d.unit_price
            * (1 - d.unit_price_discount) AS net_sales,
        d.order_qty * c.standard_cost AS estimated_cogs
    FROM analytics.sales_order_detail AS d
    INNER JOIN analytics.sales_order_header AS h
        ON d.sales_order_id = h.sales_order_id
    LEFT JOIN analytics.product_cost_history AS c
        ON d.product_id = c.product_id
        AND h.order_date >= c.start_date
        AND (
            h.order_date <= c.end_date
            OR c.end_date IS NULL
        )
)
SELECT
    ROUND(SUM(net_sales), 2) AS covered_net_sales,
    ROUND(SUM(estimated_cogs), 2) AS estimated_cogs,
    ROUND(SUM(net_sales - estimated_cogs), 2)
        AS estimated_gross_profit,
    ROUND(
        100.0 * SUM(net_sales - estimated_cogs)
        / NULLIF(SUM(net_sales), 0), 2
    ) AS estimated_gross_margin_pct
FROM sales_costs
WHERE estimated_cogs IS NOT NULL;

-- Exercise 6: Estimated profitability by category
WITH category_sales AS (
    SELECT
        pc.name AS category_name,
        d.order_qty * d.unit_price
            * (1 - d.unit_price_discount) AS net_sales,
        d.order_qty * c.standard_cost AS estimated_cogs
    FROM analytics.sales_order_detail AS d
    INNER JOIN analytics.sales_order_header AS h
        ON d.sales_order_id = h.sales_order_id
    INNER JOIN analytics.product AS p
        ON d.product_id = p.product_id
    INNER JOIN analytics.product_subcategory AS s
        ON p.product_subcategory_id = s.product_subcategory_id
    INNER JOIN analytics.product_category AS pc
        ON s.product_category_id = pc.product_category_id
    LEFT JOIN analytics.product_cost_history AS c
        ON d.product_id = c.product_id
        AND h.order_date >= c.start_date
        AND (
            h.order_date <= c.end_date
            OR c.end_date IS NULL
        )
)
SELECT
    category_name,
    ROUND(SUM(net_sales), 2) AS covered_net_sales,
    ROUND(SUM(estimated_cogs), 2) AS estimated_cogs,
    ROUND(SUM(net_sales - estimated_cogs), 2)
        AS estimated_gross_profit,
    ROUND(
        100.0 * SUM(net_sales - estimated_cogs)
        / NULLIF(SUM(net_sales), 0), 2
    ) AS estimated_margin_pct
FROM category_sales
WHERE estimated_cogs IS NOT NULL
GROUP BY category_name
ORDER BY estimated_gross_profit DESC;

-- Exercise 7A: Full-year sales growth
WITH annual_sales AS (
    SELECT
        EXTRACT(YEAR FROM h.order_date) AS sales_year,
        SUM(
            d.order_qty * d.unit_price
            * (1 - d.unit_price_discount)
        ) AS net_sales
    FROM analytics.sales_order_detail AS d
    INNER JOIN analytics.sales_order_header AS h
        ON d.sales_order_id = h.sales_order_id
    WHERE h.order_date >= '2012-01-01'
        AND h.order_date < '2014-01-01'
    GROUP BY EXTRACT(YEAR FROM h.order_date)
),
yearly_comparison AS (
    SELECT
        sales_year,
        net_sales,
        LAG(net_sales) OVER (
            ORDER BY sales_year
        ) AS previous_year_sales
    FROM annual_sales
)
SELECT
    sales_year,
    ROUND(net_sales, 2) AS net_sales,
    ROUND(previous_year_sales, 2) AS previous_year_sales,
    ROUND(
        100.0 * (net_sales - previous_year_sales)
        / NULLIF(previous_year_sales, 0), 2
    ) AS yoy_growth_pct
FROM yearly_comparison
ORDER BY sales_year;

-- Exercise 7B: Comparable January-June growth
-- Intentional variation: compare the same six months rather than full years.
WITH ytd_sales AS (
    SELECT
        EXTRACT(YEAR FROM h.order_date) AS sales_year,
        SUM(
            d.order_qty * d.unit_price
            * (1 - d.unit_price_discount)
        ) AS net_sales
    FROM analytics.sales_order_detail AS d
    INNER JOIN analytics.sales_order_header AS h
        ON d.sales_order_id = h.sales_order_id
    WHERE EXTRACT(MONTH FROM h.order_date) <= 6
        AND EXTRACT(YEAR FROM h.order_date)
            BETWEEN 2012 AND 2014
    GROUP BY EXTRACT(YEAR FROM h.order_date)
),
comparison AS (
    SELECT
        sales_year,
        net_sales,
        LAG(net_sales) OVER (
            ORDER BY sales_year
        ) AS previous_year_sales
    FROM ytd_sales
)
SELECT
    sales_year,
    ROUND(net_sales, 2) AS ytd_net_sales,
    ROUND(previous_year_sales, 2) AS previous_ytd_sales,
    ROUND(
        100.0 * (net_sales - previous_year_sales)
        / NULLIF(previous_year_sales, 0), 2
    ) AS yoy_growth_pct
FROM comparison
ORDER BY sales_year;

-- Exercise 8A: Create a practice reporting view
-- Exercise-only view. The maintained reporting layer is in sql/06_reporting_views.sql.
CREATE OR REPLACE VIEW analytics.vw_practice_sales AS
SELECT
    d.sales_order_id,
    d.sales_order_detail_id,
    h.order_date,
    d.product_id,
    p.name AS product_name,
    h.customer_id,
    h.territory_id,
    d.order_qty,
    d.unit_price,
    d.unit_price_discount,
    d.order_qty * d.unit_price
        * (1 - d.unit_price_discount) AS net_sales
FROM analytics.sales_order_detail AS d
INNER JOIN analytics.sales_order_header AS h
    ON d.sales_order_id = h.sales_order_id
INNER JOIN analytics.product AS p
    ON d.product_id = p.product_id;

-- Exercise 8B: Retrieve data from the view
SELECT *
FROM analytics.vw_practice_sales
LIMIT 10;

-- Exercise 8C: Validate reporting totals
SELECT
    COUNT(*) AS total_lines,
    COUNT(DISTINCT sales_order_id) AS total_orders,
    SUM(order_qty) AS total_units,
    ROUND(SUM(net_sales), 2) AS total_net_sales
FROM analytics.vw_practice_sales;

-- Exercise 8D: Product performance using a view
SELECT
    product_id,
    product_name,
    ROUND(SUM(net_sales), 2) AS total_net_sales
FROM analytics.vw_practice_sales
GROUP BY product_id, product_name
ORDER BY total_net_sales DESC
LIMIT 5;
