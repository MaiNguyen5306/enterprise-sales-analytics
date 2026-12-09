-- Install with psql --single-transaction. Source tables and practice view are untouched.
\set ON_ERROR_STOP on

CREATE OR REPLACE VIEW analytics.vw_sales_detail AS
WITH lines AS (
    SELECT d.sales_order_id, d.sales_order_detail_id, h.order_date, h.customer_id,
           h.territory_id, t.name AS territory_name, h.online_order_flag,
           d.product_id, p.name AS product_name, c.product_category_id, c.name AS category_name,
           d.order_qty, d.unit_price, d.unit_price_discount,
           d.order_qty * d.unit_price AS gross_merchandise_sales,
           d.order_qty * d.unit_price * d.unit_price_discount AS line_discounts,
           d.order_qty * d.unit_price * (1 - d.unit_price_discount) AS net_sales,
           cost.match_count AS cost_match_count,
           CASE WHEN cost.match_count = 1 THEN cost.standard_cost END AS historical_standard_cost
    FROM analytics.sales_order_detail d
    JOIN analytics.sales_order_header h USING (sales_order_id)
    JOIN analytics.product p USING (product_id)
    LEFT JOIN analytics.product_subcategory s USING (product_subcategory_id)
    LEFT JOIN analytics.product_category c USING (product_category_id)
    LEFT JOIN analytics.sales_territory t ON t.territory_id = h.territory_id
    LEFT JOIN LATERAL (
        SELECT count(*) AS match_count, min(c.standard_cost) AS standard_cost
        FROM analytics.product_cost_history c
        WHERE c.product_id = d.product_id AND c.start_date <= h.order_date
          AND (c.end_date IS NULL OR c.end_date >= h.order_date)
    ) cost ON true
    WHERE h.status = 5
)
SELECT lines.*,
       CASE WHEN cost_match_count = 1 THEN net_sales END AS covered_net_sales,
       order_qty * historical_standard_cost AS estimated_standard_cogs,
       net_sales - order_qty * historical_standard_cost AS estimated_gross_profit
FROM lines;

CREATE OR REPLACE VIEW analytics.vw_order_performance AS
WITH detail AS (
    SELECT sales_order_id, count(*) AS order_lines, sum(order_qty) AS units,
           sum(gross_merchandise_sales) AS gross_merchandise_sales,
           sum(line_discounts) AS line_discounts, sum(net_sales) AS net_sales,
           sum(covered_net_sales) AS covered_net_sales,
           sum(estimated_standard_cogs) AS estimated_standard_cogs,
           sum(estimated_gross_profit) AS estimated_gross_profit
    FROM analytics.vw_sales_detail GROUP BY sales_order_id
)
SELECT h.sales_order_id, h.order_date, h.customer_id, h.territory_id, h.subtotal AS source_subtotal,
       d.order_lines, d.units, d.gross_merchandise_sales, d.line_discounts, d.net_sales,
       h.subtotal - d.net_sales AS reconciliation_difference,
       d.covered_net_sales, d.estimated_standard_cogs, d.estimated_gross_profit
FROM analytics.sales_order_header h
LEFT JOIN detail d USING (sales_order_id)
WHERE h.status = 5;

-- Only one dimension is populated per row. Keep identifying keys for unknown buckets.
CREATE OR REPLACE VIEW analytics.vw_performance_rollup AS
WITH lines AS (
    SELECT d.*, date_trunc('month', order_date)::date AS month_start,
           date_trunc('quarter', order_date)::date AS quarter_start
    FROM analytics.vw_sales_detail d
), rollup AS (
    SELECT CASE GROUPING(month_start, quarter_start, product_id, product_category_id, territory_id)
               WHEN 15 THEN 'month' WHEN 23 THEN 'quarter' WHEN 27 THEN 'product'
               WHEN 29 THEN 'category' WHEN 30 THEN 'territory' ELSE 'overall' END AS dimension,
           coalesce(month_start, quarter_start) AS period_start,
           coalesce(product_id, product_category_id, territory_id) AS dimension_id,
           coalesce(product_name, category_name, territory_name) AS dimension_name,
           count(*) AS order_lines, count(DISTINCT sales_order_id) AS orders,
           count(DISTINCT customer_id) AS purchasing_accounts,
           sum(order_qty) AS units, sum(gross_merchandise_sales) AS gross_merchandise_sales,
           sum(line_discounts) AS line_discounts, sum(net_sales) AS net_sales,
           count(*) FILTER (WHERE cost_match_count = 1) AS covered_lines,
           count(*) FILTER (WHERE cost_match_count = 0) AS missing_cost_lines,
           count(*) FILTER (WHERE cost_match_count > 1) AS ambiguous_cost_lines,
           sum(covered_net_sales) AS covered_net_sales,
           coalesce(sum(net_sales) FILTER (WHERE cost_match_count <> 1), 0) AS uncovered_net_sales,
           sum(estimated_standard_cogs) AS estimated_standard_cogs,
           sum(estimated_gross_profit) AS estimated_gross_profit
    FROM lines
    GROUP BY GROUPING SETS ((), (month_start), (quarter_start), (product_id, product_name),
                           (product_category_id, category_name), (territory_id, territory_name))
), metrics AS (
    SELECT r.*,
           100 * estimated_gross_profit / NULLIF(covered_net_sales, 0) AS estimated_gross_margin_pct,
           net_sales / NULLIF(orders, 0) AS average_order_value,
           units::numeric / NULLIF(orders, 0) AS average_units_per_order,
           100 * covered_lines::numeric / NULLIF(order_lines, 0) AS line_cost_coverage_pct,
           100 * CASE WHEN order_lines > 0 THEN coalesce(covered_net_sales, 0) END
               / NULLIF(net_sales, 0) AS sales_cost_coverage_pct,
           max(net_sales) FILTER (WHERE dimension = 'overall') OVER () AS overall_net_sales
    FROM rollup r
)
SELECT metrics.*, 100 * net_sales / NULLIF(overall_net_sales, 0) AS sales_contribution_pct
FROM metrics;

CREATE OR REPLACE VIEW analytics.vw_overall_kpis AS
SELECT * FROM analytics.vw_performance_rollup WHERE dimension = 'overall';

-- The calendar emits absent months explicitly. Completeness describes extract
-- coverage, using bounds and observed months, rather than audited business completeness.
CREATE OR REPLACE VIEW analytics.vw_reporting_calendar AS
WITH bounds AS (
    SELECT min(order_date)::date AS first_day, max(order_date)::date AS last_day
    FROM analytics.sales_order_header WHERE status = 5
), months AS (
    SELECT m.period_start::date AS month_start,
           m.period_start::date >= b.first_day
               AND (m.period_start + interval '1 month - 1 day')::date <= b.last_day AS within_bounds,
           EXISTS (
               SELECT 1 FROM analytics.sales_order_header h
               WHERE h.status = 5 AND h.order_date >= m.period_start
                 AND h.order_date < m.period_start + interval '1 month'
           ) AS observed
    FROM bounds b
    CROSS JOIN LATERAL generate_series(date_trunc('month', b.first_day::timestamp),
        date_trunc('month', b.last_day::timestamp), interval '1 month') m(period_start)
)
SELECT 'month'::text AS dimension, month_start AS period_start,
       observed::integer AS observed_months, within_bounds AND observed AS is_complete
FROM months
UNION ALL
SELECT 'quarter', date_trunc('quarter', month_start)::date,
       count(*) FILTER (WHERE observed)::integer,
       count(*) = 3 AND bool_and(within_bounds AND observed)
FROM months GROUP BY date_trunc('quarter', month_start);

CREATE OR REPLACE VIEW analytics.vw_monthly_performance AS
SELECT c.period_start AS report_period, c.observed_months, c.is_complete, r.*
FROM analytics.vw_reporting_calendar c
LEFT JOIN analytics.vw_performance_rollup r USING (dimension, period_start)
WHERE c.dimension = 'month';

CREATE OR REPLACE VIEW analytics.vw_quarterly_performance AS
SELECT c.period_start AS report_period, c.observed_months, c.is_complete, r.*
FROM analytics.vw_reporting_calendar c
LEFT JOIN analytics.vw_performance_rollup r USING (dimension, period_start)
WHERE c.dimension = 'quarter';

CREATE OR REPLACE VIEW analytics.vw_product_performance AS
SELECT * FROM analytics.vw_performance_rollup WHERE dimension = 'product';

CREATE OR REPLACE VIEW analytics.vw_category_performance AS
SELECT * FROM analytics.vw_performance_rollup WHERE dimension = 'category';

CREATE OR REPLACE VIEW analytics.vw_territory_performance AS
SELECT * FROM analytics.vw_performance_rollup WHERE dimension = 'territory';

CREATE OR REPLACE VIEW analytics.vw_customer_segments AS
WITH account_totals AS (
    SELECT c.customer_id, count(o.sales_order_id) AS orders,
           coalesce(sum(o.units), 0) AS units, coalesce(sum(o.net_sales), 0) AS net_sales
    FROM analytics.customer c LEFT JOIN analytics.vw_order_performance o USING (customer_id)
    GROUP BY c.customer_id
), segments AS (
    SELECT CASE WHEN orders = 0 THEN 'No orders' WHEN orders = 1 THEN 'One-time'
                WHEN orders <= 4 THEN 'Repeat' ELSE 'Frequent' END AS purchase_frequency,
           orders, units, net_sales
    FROM account_totals
)
SELECT purchase_frequency, count(*) AS accounts, count(*) FILTER (WHERE orders > 0) AS purchasing_accounts,
       sum(orders) AS orders, sum(units) AS units, sum(net_sales) AS net_sales,
       sum(net_sales) / NULLIF(sum(orders), 0) AS average_order_value,
       100 * sum(net_sales) / NULLIF(sum(sum(net_sales)) OVER (), 0) AS sales_contribution_pct
FROM segments GROUP BY purchase_frequency;

CREATE OR REPLACE VIEW analytics.vw_comparable_period_growth AS
WITH periods AS (
    SELECT c.period_kind, extract(year FROM m.report_period)::integer AS sales_year,
           count(*) FILTER (WHERE m.observed_months = 1) AS observed_months,
           count(*) = c.expected_months AND bool_and(m.is_complete AND m.net_sales IS NOT NULL) AS is_complete,
           sum(m.net_sales) AS net_sales
    FROM analytics.vw_monthly_performance m
    CROSS JOIN (VALUES ('calendar_year', 12), ('january_june', 6)) c(period_kind, expected_months)
    WHERE c.period_kind = 'calendar_year' OR extract(month FROM m.report_period) <= 6
    GROUP BY c.period_kind, extract(year FROM m.report_period), c.expected_months
)
SELECT cur.*, CASE WHEN prev.is_complete THEN prev.net_sales END AS previous_comparable_net_sales,
       CASE WHEN cur.is_complete AND prev.is_complete
            THEN 100 * (cur.net_sales - prev.net_sales) / NULLIF(prev.net_sales, 0) END AS yoy_growth_pct
FROM periods cur
LEFT JOIN periods prev ON cur.period_kind = prev.period_kind AND cur.sales_year = prev.sales_year + 1;
