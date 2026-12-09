-- Run with psql --single-transaction. False or NULL checks fail the run.
\set ON_ERROR_STOP on
CREATE TEMP TABLE kpi_checks (name text PRIMARY KEY, passed boolean) ON COMMIT DROP;

WITH source AS (
    SELECT count(*) AS lines, count(DISTINCT sales_order_id) AS orders,
           sum(order_qty) AS units, sum(order_qty * unit_price) AS gross,
           sum(order_qty * unit_price * unit_price_discount) AS discounts,
           sum(order_qty * unit_price * (1 - unit_price_discount)) AS net
    FROM analytics.sales_order_detail JOIN analytics.sales_order_header USING (sales_order_id)
    WHERE status = 5
), detail AS (
    SELECT count(*) AS lines, count(DISTINCT (sales_order_id, sales_order_detail_id)) AS unique_keys,
           count(DISTINCT sales_order_id) AS orders, sum(order_qty) AS units,
           count(*) FILTER (WHERE cost_match_count <> 1 AND
                (historical_standard_cost IS NOT NULL OR covered_net_sales IS NOT NULL
                  OR estimated_standard_cogs IS NOT NULL OR estimated_gross_profit IS NOT NULL)) AS bad_cost_nulls,
           count(*) FILTER (WHERE cost_match_count = 1 AND
                (covered_net_sales IS DISTINCT FROM net_sales
                 OR estimated_standard_cogs IS DISTINCT FROM order_qty * historical_standard_cost
                 OR estimated_gross_profit IS DISTINCT FROM net_sales - estimated_standard_cogs)) AS bad_covered_costs
    FROM analytics.vw_sales_detail
), orders AS (
    SELECT count(*) AS orders, count(*) FILTER (WHERE order_lines IS NULL) AS missing_details,
           max(abs(reconciliation_difference)) AS max_error, sum(source_subtotal) AS source_subtotal,
           sum(net_sales) AS net_sales
    FROM analytics.vw_order_performance
), dimensions AS (
    SELECT dimension, sum(order_lines) AS lines, sum(units) AS units, sum(net_sales) AS net,
           sum(covered_net_sales) AS covered, sum(estimated_standard_cogs) AS cogs,
           sum(estimated_gross_profit) AS profit, sum(covered_lines) AS covered_lines,
           sum(sales_contribution_pct) AS contribution
    FROM analytics.vw_performance_rollup WHERE dimension <> 'overall' GROUP BY dimension
), customers AS (
    SELECT sum(accounts) AS accounts, sum(purchasing_accounts) AS purchasers,
           sum(orders) AS orders, sum(units) AS units, sum(net_sales) AS net
    FROM analytics.vw_customer_segments
)
INSERT INTO kpi_checks
SELECT check_name, passed
FROM source s CROSS JOIN detail d CROSS JOIN orders o CROSS JOIN customers c
CROSS JOIN analytics.vw_overall_kpis k
CROSS JOIN LATERAL (VALUES
    ('Canonical line count', d.lines = s.lines AND d.lines = 121317 AND d.lines = k.order_lines),
    ('Canonical unique line keys', d.lines = d.unique_keys),
    ('Eligible order count', d.orders = s.orders AND o.orders = s.orders AND k.orders = s.orders AND s.orders = 31465),
    ('Units sold', d.units = s.units AND k.units = s.units AND s.units = 274914),
    ('Gross sales and discounts', k.gross_merchandise_sales = s.gross AND k.line_discounts = s.discounts),
    ('Net sales', k.net_sales = s.net AND k.net_sales = s.gross - s.discounts AND o.net_sales = s.net),
    ('Order subtotal and line presence', o.max_error <= 0.00005 AND o.missing_details = 0
        AND o.source_subtotal = (SELECT sum(subtotal) FROM analytics.sales_order_header WHERE status = 5)
        AND NOT EXISTS (SELECT 1 FROM analytics.sales_order_detail line
            LEFT JOIN analytics.sales_order_header header USING (sales_order_id)
            WHERE header.sales_order_id IS NULL)),
    ('All five reporting dimensions reconcile', (SELECT count(*) FROM dimensions) = 5
        AND (SELECT bool_and(x.lines = k.order_lines AND x.units = k.units AND x.net = k.net_sales
            AND x.covered = k.covered_net_sales AND x.cogs = k.estimated_standard_cogs
            AND x.profit = k.estimated_gross_profit AND x.covered_lines = k.covered_lines
            AND abs(x.contribution - 100) < 0.000000000001) FROM dimensions x)),
    ('No ambiguous historical costs or overlapping periods', k.ambiguous_cost_lines = 0 AND NOT EXISTS (
        SELECT 1 FROM analytics.product_cost_history a JOIN analytics.product_cost_history b
          ON a.product_id = b.product_id AND a.start_date < b.start_date
         AND (a.end_date IS NULL OR a.end_date >= b.start_date))),
    ('Missing costs remain NULL', k.missing_cost_lines = 64 AND d.bad_cost_nulls = 0),
    ('Matched cost and profit at line grain', d.bad_covered_costs = 0 AND k.covered_lines = 121253),
    ('Covered and uncovered sales', k.covered_net_sales + k.uncovered_net_sales = k.net_sales
        AND k.uncovered_net_sales = 37107.2220),
    ('Estimated gross profit', k.estimated_gross_profit = k.covered_net_sales - k.estimated_standard_cogs),
    ('Weighted gross margin', abs(k.estimated_gross_margin_pct * k.covered_net_sales
        - 100 * k.estimated_gross_profit) < 0.000001),
    ('Average order value and units', abs(k.average_order_value * k.orders - k.net_sales) < 0.000001
        AND abs(k.average_units_per_order * k.orders - k.units) < 0.000001),
    ('Cost coverage ratios', abs(k.line_cost_coverage_pct * k.order_lines - 100 * k.covered_lines) < 0.000001
        AND abs(k.sales_cost_coverage_pct * k.net_sales - 100 * k.covered_net_sales) < 0.000001),
    ('Customer population', c.accounts = (SELECT count(*) FROM analytics.customer)
        AND c.accounts = 19820 AND c.purchasers = k.purchasing_accounts
        AND c.purchasers = 19119 AND c.orders = k.orders AND c.units = k.units AND c.net = k.net_sales),
    ('Zero denominator for observed no-order segment', EXISTS (
        SELECT 1 FROM analytics.vw_customer_segments WHERE purchase_frequency = 'No orders'
           AND accounts = 701 AND orders = 0 AND average_order_value IS NULL))
) checks(check_name, passed);

WITH expected(kind, sales_year, complete, expected_growth) AS (
    VALUES ('calendar_year', 2011, false, NULL::numeric), ('calendar_year', 2012, true, NULL),
           ('calendar_year', 2013, true, 30.12), ('calendar_year', 2014, false, NULL),
           ('january_june', 2011, false, NULL), ('january_june', 2012, true, NULL),
           ('january_june', 2013, true, 8.39), ('january_june', 2014, true, 7.40)
)
INSERT INTO kpi_checks
SELECT 'Comparable periods and growth',
       count(*) = 8 AND bool_and(e.complete IS NOT DISTINCT FROM g.is_complete
           AND e.expected_growth IS NOT DISTINCT FROM round(g.yoy_growth_pct, 2))
FROM expected e FULL JOIN analytics.vw_comparable_period_growth g
    ON e.kind = g.period_kind AND e.sales_year = g.sales_year;

INSERT INTO kpi_checks
SELECT 'Partial month and quarter flags',
       (SELECT count(*) FROM analytics.vw_monthly_performance) = 38
       AND (SELECT array_agg(report_period ORDER BY report_period)
            FROM analytics.vw_monthly_performance WHERE NOT is_complete) = ARRAY[DATE '2011-05-01']
       AND (SELECT count(*) FROM analytics.vw_quarterly_performance) = 13
       AND (SELECT array_agg(report_period ORDER BY report_period)
            FROM analytics.vw_quarterly_performance WHERE NOT is_complete) = ARRAY[DATE '2011-04-01'];

-- Review unmatched sales by each dimension without exposing transaction rows.
WITH uncovered AS (
    SELECT * FROM analytics.vw_sales_detail WHERE cost_match_count <> 1
)
SELECT CASE GROUPING(product_name, category_name, territory_name, period_start)
           WHEN 7 THEN 'product' WHEN 11 THEN 'category'
           WHEN 13 THEN 'territory' WHEN 14 THEN 'month' END AS dimension,
       coalesce(product_name, category_name, territory_name, period_start::text, 'Unknown') AS bucket,
       count(*) AS lines, sum(net_sales) AS uncovered_net_sales
FROM (SELECT uncovered.*, date_trunc('month', order_date)::date AS period_start FROM uncovered) d
GROUP BY GROUPING SETS ((product_name), (category_name), (territory_name), (period_start))
ORDER BY dimension, uncovered_net_sales DESC, bucket;

SELECT count(*) FILTER (WHERE d.order_date = c.start_date) AS lines_at_cost_start,
       count(*) FILTER (WHERE d.order_date = c.end_date) AS lines_at_cost_end,
       count(*) FILTER (WHERE c.end_date IS NULL) AS lines_using_open_periods
FROM analytics.vw_sales_detail d
JOIN analytics.product_cost_history c ON c.product_id = d.product_id
 AND c.start_date <= d.order_date AND (c.end_date IS NULL OR c.end_date >= d.order_date)
WHERE d.cost_match_count = 1;

SELECT name, CASE WHEN passed IS TRUE THEN 'PASS' ELSE 'FAIL' END AS result
FROM kpi_checks ORDER BY name;
DO $$
BEGIN
    IF (SELECT count(*) FROM kpi_checks) <> 20
        OR EXISTS (SELECT 1 FROM kpi_checks WHERE passed IS NOT TRUE) THEN
        RAISE EXCEPTION 'KPI validation failed. Review the check results above.';
    END IF;
END
$$;
