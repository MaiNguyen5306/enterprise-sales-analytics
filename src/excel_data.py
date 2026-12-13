"""Load the validated aggregate export contract and reconcile it using Decimal."""

import csv
import json
from dataclasses import dataclass
from datetime import date, datetime
from decimal import Decimal
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "data" / "processed" / "reporting"

ROLLUP = tuple("""dimension period_start dimension_id dimension_name order_lines orders purchasing_accounts
units gross_merchandise_sales line_discounts net_sales covered_lines missing_cost_lines ambiguous_cost_lines
covered_net_sales uncovered_net_sales estimated_standard_cogs estimated_gross_profit estimated_gross_margin_pct
average_order_value average_units_per_order line_cost_coverage_pct sales_cost_coverage_pct overall_net_sales
sales_contribution_pct""".split())
PERIOD = ("report_period", "observed_months", "is_complete") + ROLLUP
DATASETS = {
    "overall_kpis": ("Data_KPIs", "KpiSource", ROLLUP, ("dimension",)),
    "monthly_performance": ("Data_Monthly", "MonthlySource", PERIOD, ("report_period",)),
    "quarterly_performance": ("Data_Quarterly", "QuarterlySource", PERIOD, ("report_period",)),
    "product_performance": ("Data_Products", "ProductSource", ROLLUP, ("dimension_id",)),
    "category_performance": ("Data_Categories", "CategorySource", ROLLUP, ("dimension_id",)),
    "territory_performance": ("Data_Territories", "TerritorySource", ROLLUP, ("dimension_id",)),
    "customer_segments": ("Data_Customers", "CustomerSource",
        tuple("purchase_frequency accounts purchasing_accounts orders units net_sales average_order_value sales_contribution_pct".split()),
        ("purchase_frequency",)),
    "comparable_period_growth": ("Data_Growth", "GrowthSource",
        tuple("period_kind sales_year observed_months is_complete net_sales previous_comparable_net_sales yoy_growth_pct".split()),
        ("period_kind", "sales_year")),
}
COUNTS = set("""dimension_id order_lines orders purchasing_accounts units covered_lines missing_cost_lines
ambiguous_cost_lines observed_months accounts sales_year""".split())
TEXT = {"dimension", "dimension_name", "purchase_frequency", "period_kind"}
DATES = {"period_start", "report_period"}
RATIO = Decimal("0.000000000001")


@dataclass
class Batch:
    path: Path
    rows: dict
    generated_at: datetime

    @property
    def overall(self):
        return self.rows["overall_kpis"][0]


def require(condition, message):
    if not condition:
        raise ValueError(message)


def typed(field, value):
    if value == "":
        return None
    if field in TEXT:
        return value
    if field in DATES:
        return date.fromisoformat(value)
    if field == "is_complete":
        require(value in {"True", "False"}, f"Invalid period flag: {value}")
        return value == "True"
    if field in COUNTS:
        result = int(value)
        require(result >= 0, f"Negative count or ID: {field}")
        return result
    result = Decimal(value)
    require(result.is_finite(), f"Non-finite numeric field: {field}")
    return result


def excel_value(field, value):
    return value / 100 if field.endswith("_pct") and value is not None else value


def load_batch(path=None):
    if path is None:
        candidates = sorted((p for p in ROOT.iterdir() if p.is_dir() and not p.name.startswith(".")),
                            reverse=True)
        require(candidates, "No published reporting batch. Run scripts/refresh_reports.sh.")
        path = candidates[0]
    path = Path(path).resolve()
    manifest = json.loads((path / "manifest.json").read_text(encoding="utf-8"))
    require(isinstance(manifest, dict), "Invalid reporting manifest.")
    require(manifest.get("dataset_grain") == "aggregate", "Expected an aggregate batch.")
    require(manifest.get("validation") == {"python": "passed", "comparisons": 19},
            "Manifest does not attest to the expected Python validation.")
    require(manifest.get("monetary_basis") == "source monetary units; currency compatibility unconfirmed",
            "Unexpected monetary basis.")
    generated = datetime.fromisoformat(manifest["generated_at_utc"])
    require(generated.tzinfo is not None, "Manifest requires a timezone-aware timestamp.")
    files = manifest["files"]
    require(isinstance(files, list) and len(files) == len(DATASETS)
            and all(isinstance(item, dict) for item in files), "Incorrect manifest file list.")
    counts = {item["filename"]: item["rows"] for item in files}
    require(counts.keys() == {f"{name}.csv" for name in DATASETS}, "Manifest CSV names do not match.")
    rows = {}
    for name, (_, _, columns, keys) in DATASETS.items():
        filename = f"{name}.csv"
        with (path / filename).open(newline="", encoding="utf-8") as source:
            reader = csv.DictReader(source)
            require(tuple(reader.fieldnames or ()) == columns, f"{filename}: unexpected columns.")
            records = []
            for raw in reader:
                require(None not in raw and all(v is not None for v in raw.values()),
                        f"{filename}: malformed CSV row.")
                records.append({column: typed(column, raw[column]) for column in columns})
        require(type(counts[filename]) is int and len(records) == counts[filename] and records,
                f"{filename}: row count inconsistent with manifest.")
        ids = [tuple(row[key] for key in keys) for row in records]
        require(len(set(ids)) == len(ids) and all(None not in key for key in ids),
                f"{filename}: duplicate or missing identifiers.")
        rows[name] = sorted(records, key=lambda row: tuple(row[key] for key in keys))
    require(len(rows["overall_kpis"]) == 1 and rows["overall_kpis"][0]["dimension"] == "overall",
            "Overall dataset must have one overall row.")
    territories = [r["dimension_name"] for r in rows["territory_performance"]]
    require(len(territories) == 10 and None not in territories and len(set(territories)) == 10,
            "Territory selector requires ten uniquely named territories for this snapshot.")
    return Batch(path, rows, generated)


def number(row, field):
    value = row[field]
    return value if value is not None else Decimal(0)


def reconcile(batch):
    """Recompute additive totals, ratios and equivalent-period growth independently."""
    rows, overall = batch.rows, batch.overall
    checks = 0

    def compare(actual, expected, label, tolerance=0):
        nonlocal checks
        equal = actual is expected if actual is None or expected is None else abs(actual - expected) <= tolerance
        require(equal, f"{label}: expected {expected}, found {actual}.")
        checks += 1

    def ratio(top, bottom, scale=1):
        return Decimal(top) * scale / bottom if bottom else None

    additive = ("order_lines", "units", "gross_merchandise_sales", "line_discounts", "net_sales",
                "covered_lines", "missing_cost_lines", "ambiguous_cost_lines", "covered_net_sales",
                "uncovered_net_sales", "estimated_standard_cogs", "estimated_gross_profit")
    for name in list(DATASETS)[:6]:
        records = rows[name]
        for field in additive:
            compare(sum(number(r, field) for r in records), overall[field], f"{name} {field}")
        for record in records:
            if record["order_lines"] is None:
                require(name in {"monthly_performance", "quarterly_performance"} and not record["is_complete"]
                        and all(record[field] is None for field in additive),
                        f"{name}: invalid empty period.")
                continue
            r = record
            compare(r["gross_merchandise_sales"] - r["line_discounts"], r["net_sales"], f"{name} sales")
            compare(number(r, "covered_net_sales") + r["uncovered_net_sales"], r["net_sales"], f"{name} coverage")
            compare(r["covered_lines"] + r["missing_cost_lines"] + r["ambiguous_cost_lines"],
                    r["order_lines"], f"{name} coverage counts")
            require(r["ambiguous_cost_lines"] == 0, f"{name}: ambiguous costs.")
            if r["covered_lines"]:
                compare(r["covered_net_sales"] - r["estimated_standard_cogs"],
                        r["estimated_gross_profit"], f"{name} profit")
            else:
                require(all(r[field] is None for field in ("covered_net_sales", "estimated_standard_cogs",
                        "estimated_gross_profit")), f"{name}: uncovered costs must remain blank.")
            for field, expected in {
                "estimated_gross_margin_pct": ratio(number(r, "estimated_gross_profit"), r["covered_net_sales"], 100),
                "sales_cost_coverage_pct": ratio(number(r, "covered_net_sales"), r["net_sales"], 100),
                "line_cost_coverage_pct": ratio(r["covered_lines"], r["order_lines"], 100),
                "sales_contribution_pct": ratio(r["net_sales"], overall["net_sales"], 100),
                "average_order_value": ratio(r["net_sales"], r["orders"]),
                "average_units_per_order": ratio(r["units"], r["orders"]),
            }.items():
                compare(r[field], expected, f"{name} {field}", RATIO)

    segments = rows["customer_segments"]
    require({r["purchase_frequency"] for r in segments} == {"No orders", "One-time", "Repeat", "Frequent"},
            "Unexpected customer segments.")
    for field in ("net_sales", "orders", "units", "purchasing_accounts"):
        compare(sum(r[field] for r in segments), overall[field], f"Customer {field}")
    for r in segments:
        compare(r["purchasing_accounts"], 0 if r["purchase_frequency"] == "No orders" else r["accounts"],
                "Customer population")
        compare(r["average_order_value"], ratio(r["net_sales"], r["orders"]), "Segment order value", RATIO)
        compare(r["sales_contribution_pct"], ratio(r["net_sales"], overall["net_sales"], 100),
                "Segment contribution", RATIO)

    months = {r["report_period"]: r for r in rows["monthly_performance"]}
    expected_months = {date(year, month, 1) for year in range(2011, 2015) for month in range(1, 13)
                       if date(2011, 5, 1) <= date(year, month, 1) <= date(2014, 6, 1)}
    require(months.keys() == expected_months, "Monthly calendar is incomplete or outside the extract.")
    for day, row in months.items():
        require(row["is_complete"] == (day != date(2011, 5, 1) and row["observed_months"] == 1),
                f"Incorrect month completeness: {day}.")
    quarters = {r["report_period"]: r for r in rows["quarterly_performance"]}
    require(quarters.keys() == {date(day.year, (day.month - 1) // 3 * 3 + 1, 1) for day in months},
            "Quarterly calendar does not cover the months.")
    for start, row in quarters.items():
        selected = [m for day, m in months.items() if day.year == start.year and start.month <= day.month < start.month + 3]
        require(row["is_complete"] == (len(selected) == 3 and all(m["is_complete"] for m in selected)),
                f"Incorrect quarter completeness: {start}.")
        compare(number(row, "net_sales"), sum(number(m, "net_sales") for m in selected), f"{start} quarter sales")
    growth = {(r["period_kind"], r["sales_year"]): r for r in rows["comparable_period_growth"]}
    require(growth.keys() == {(kind, year) for kind in ("calendar_year", "january_june")
                              for year in range(2011, 2015)}, "Missing growth periods.")
    for (kind, year), row in growth.items():
        expected_month_count = 12 if kind == "calendar_year" else 6
        selected = [r for day, r in months.items() if day.year == year and day.month <= expected_month_count]
        complete = len(selected) == expected_month_count and all(m["is_complete"] for m in selected)
        require(row["is_complete"] == complete, f"Incorrect growth completeness: {kind} {year}.")
        compare(row["net_sales"], sum(number(r, "net_sales") for r in selected), f"{kind} {year} sales")
        previous = growth.get((kind, year - 1))
        baseline = previous["net_sales"] if previous and previous["is_complete"] else None
        compare(row["previous_comparable_net_sales"], baseline, "Prior comparable sales")
        expected = ratio(row["net_sales"] - baseline, baseline, 100) if complete and baseline else None
        compare(row["yoy_growth_pct"], expected, f"{kind} {year} growth", RATIO)
    return checks
