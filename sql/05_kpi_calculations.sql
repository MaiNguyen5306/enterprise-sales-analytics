-- Day 4 source subtotal reconciliation. Difference = source minus calculated.
-- Full precision throughout. Half of the source subtotal's 0.0001 storage
-- increment is the strict per-order tolerance.
WITH detail AS (
    SELECT sales_order_id, count(*) AS lines,
           sum(order_qty * unit_price) AS gross_merchandise_sales,
           sum(order_qty * unit_price * unit_price_discount) AS line_discounts,
           sum(order_qty * unit_price * (1 - unit_price_discount)) AS net_sales
    FROM analytics.sales_order_detail
    GROUP BY sales_order_id
), orders AS (
    SELECT h.subtotal, d.*, h.sales_order_id IS NULL AS missing_header,
           h.subtotal - d.net_sales AS difference
    FROM analytics.sales_order_header h
    FULL JOIN detail d USING (sales_order_id)
)
SELECT sum(gross_merchandise_sales) AS gross_merchandise_sales,
       sum(line_discounts) AS line_discounts,
       sum(net_sales) AS net_merchandise_sales,
       sum(subtotal) AS source_subtotal,
       sum(difference) AS signed_matched_difference,
       abs(sum(difference)) AS absolute_matched_difference,
       sum(abs(difference)) AS total_absolute_order_differences,
       max(abs(difference)) AS max_absolute_order_difference,
       sum(difference) FILTER (WHERE difference > 0) AS positive_differences,
       sum(difference) FILTER (WHERE difference < 0) AS negative_differences,
       count(*) FILTER (WHERE difference > 0) AS positive_orders,
       count(*) FILTER (WHERE difference < 0) AS negative_orders,
       count(*) FILTER (WHERE abs(difference) > 0.00005) AS above_half_storage_unit,
       count(*) FILTER (WHERE abs(difference) > 0.0001) AS above_one_storage_unit,
       count(*) FILTER (WHERE abs(difference) > 0.005) AS above_half_cent,
       count(*) FILTER (WHERE lines IS NULL) AS orders_without_detail,
       coalesce(sum(lines) FILTER (WHERE missing_header), 0) AS detail_lines_without_header
FROM orders;
