"""Independently calculate KPI components from source rows using Decimal."""

import logging
from collections import defaultdict
from decimal import Decimal, localcontext

import psycopg

from src.database import reporting_connection

LOGGER = logging.getLogger(__name__)
RATIO_TOLERANCE = Decimal("0.000000000001")
EXACT_FIELDS = (
    "order_lines", "orders", "units", "purchasing_accounts", "gross_merchandise_sales",
    "line_discounts", "net_sales", "covered_lines", "missing_cost_lines", "ambiguous_cost_lines",
    "covered_net_sales", "uncovered_net_sales", "estimated_standard_cogs", "estimated_gross_profit",
)


def source_metrics(connection):
    orders = {
        row["sales_order_id"]: (row["order_date"], row["customer_id"])
        for row in connection.execute(
            "SELECT sales_order_id, order_date, customer_id FROM analytics.sales_order_header WHERE status = 5"
        )
    }
    history = defaultdict(list)
    for row in connection.execute(
        "SELECT product_id, start_date, end_date, standard_cost FROM analytics.product_cost_history"
    ):
        history[row["product_id"]].append((row["start_date"], row["end_date"], row["standard_cost"]))

    metrics = dict.fromkeys(EXACT_FIELDS, Decimal(0))
    sold_orders, purchasers = set(), set()
    with connection.cursor(name="day4_source_lines") as cursor:
        cursor.execute(
            "SELECT sales_order_id, product_id, order_qty, unit_price, unit_price_discount "
            "FROM analytics.sales_order_detail"
        )
        for row in cursor:
            order_id = row["sales_order_id"]
            if order_id not in orders:
                continue
            order_date, customer_id = orders[order_id]
            sold_orders.add(order_id)
            purchasers.add(customer_id)
            quantity = row["order_qty"]
            gross = quantity * row["unit_price"]
            discount = gross * row["unit_price_discount"]
            net = gross - discount
            metrics["order_lines"] += 1
            metrics["units"] += quantity
            metrics["gross_merchandise_sales"] += gross
            metrics["line_discounts"] += discount
            metrics["net_sales"] += net

            matches = [
                cost for start, end, cost in history[row["product_id"]]
                if start <= order_date and (end is None or order_date <= end)
            ]
            if len(matches) == 1:
                metrics["covered_lines"] += 1
                metrics["covered_net_sales"] += net
                metrics["estimated_standard_cogs"] += quantity * matches[0]
            else:
                metrics["uncovered_net_sales"] += net
                field = "ambiguous_cost_lines" if matches else "missing_cost_lines"
                metrics[field] += 1

    metrics["orders"] = len(sold_orders)
    metrics["purchasing_accounts"] = len(purchasers)
    metrics["estimated_gross_profit"] = (
        metrics["covered_net_sales"] - metrics["estimated_standard_cogs"]
    )
    if not metrics["covered_lines"]:
        for field in ("covered_net_sales", "estimated_standard_cogs", "estimated_gross_profit"):
            metrics[field] = None
    return metrics


def ratio(numerator, denominator, scale=1):
    if numerator is None or not denominator:
        return None
    return Decimal(numerator) * scale / denominator


def validate(connection):
    with localcontext() as context:
        context.prec = 50
        expected = source_metrics(connection)
        actual = connection.execute("SELECT * FROM analytics.vw_overall_kpis").fetchone()
        if actual is None:
            raise ValueError("Overall reporting view is empty.")
        failed = [name for name in EXACT_FIELDS if actual[name] != expected[name]]
        ratios = {
            "average_order_value": ratio(expected["net_sales"], expected["orders"]),
            "average_units_per_order": ratio(expected["units"], expected["orders"]),
            "line_cost_coverage_pct": ratio(expected["covered_lines"], expected["order_lines"], 100),
            "sales_cost_coverage_pct": ratio(
                expected["covered_net_sales"] or 0, expected["net_sales"], 100
            ),
            "estimated_gross_margin_pct": ratio(
                expected["estimated_gross_profit"], expected["covered_net_sales"], 100
            ),
        }
        for name, value in ratios.items():
            sql_value = actual[name]
            if value is None or sql_value is None:
                matches = value is sql_value
            else:
                matches = abs(sql_value - value) <= RATIO_TOLERANCE
            if not matches:
                failed.append(name)
        if failed:
            raise ValueError("Python cross-validation failed for: " + ", ".join(failed))
        count = len(EXACT_FIELDS) + len(ratios)
        LOGGER.info("Python cross-validation passed %d comparisons.", count)
        return count


def main():
    logging.basicConfig(level=logging.INFO, format="%(levelname)s %(message)s")
    try:
        with reporting_connection() as connection:
            validate(connection)
    except (psycopg.Error, ValueError) as error:
        LOGGER.error("%s", error)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
