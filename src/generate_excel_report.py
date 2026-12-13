"""Generate the local management workbook from a validated reporting batch."""

import argparse
import os
from decimal import Decimal, InvalidOperation
from pathlib import Path
from tempfile import NamedTemporaryFile

from openpyxl import Workbook
from openpyxl.chart import BarChart, LineChart, Reference
from openpyxl.chart.axis import DateAxis
from openpyxl.chart.data_source import AxDataSource, StrRef
from openpyxl.formatting.rule import ColorScaleRule, FormulaRule
from openpyxl.styles import Alignment, Font, PatternFill
from openpyxl.utils import get_column_letter as col
from openpyxl.workbook.defined_name import DefinedName
from openpyxl.workbook.properties import CalcProperties
from openpyxl.worksheet.datavalidation import DataValidation
from openpyxl.worksheet.table import Table, TableStyleInfo

from src.excel_data import COUNTS, DATASETS, DATES, excel_value, load_batch, reconcile, require

FILENAME = "enterprise_sales_management_report.xlsx"
MANAGEMENT = ("Executive Summary", "Sales Trends", "Product Performance", "Territory Performance",
              "Customer Segments", "KPI Validation")
NAVY, TEAL, PALE, WHITE = "15304A", "317D82", "EDF5F6", "FFFFFF"
MONEY = '#,##0.00;[Red](#,##0.00);0.00'
COUNT, PCT, DATE = "#,##0", "0.00%", "mmm yyyy"
FINANCIAL_NOTE = "Source monetary units. Estimated profit uses effective historical standard costs on covered sales. Currency compatibility is unresolved."
LABELS = {
    "net_sales": "Net merchandise sales", "orders": "Distinct orders", "units": "Units sold",
    "purchasing_accounts": "Purchasing accounts", "average_order_value": "Average order value",
    "estimated_gross_profit": "Estimated gross profit", "estimated_gross_margin_pct": "Estimated gross margin",
    "sales_cost_coverage_pct": "Historical cost coverage by sales", "sales_contribution_pct": "Sales contribution",
    "covered_net_sales": "Cost-covered net sales", "estimated_standard_cogs": "Estimated standard COGS",
    "accounts": "Customer accounts", "yoy_growth_pct": "Comparable growth",
}


def fill(color):
    return PatternFill("solid", fgColor=color)


def fmt(field):
    if field in DATES:
        return DATE
    if field in COUNTS:
        return "0" if field == "sales_year" else COUNT
    if field.endswith("_pct"):
        return PCT
    return MONEY


def heading(ws, subtitle, width=12):
    ws.sheet_view.showGridLines = False
    ws.sheet_properties.tabColor = NAVY
    ws.freeze_panes = "B5"
    ws.merge_cells(start_row=1, start_column=1, end_row=1, end_column=width)
    ws["A1"] = ws.title
    ws["A1"].fill = fill(NAVY)
    ws["A1"].font = Font(name="Aptos", color=WHITE, size=22, bold=True)
    ws.row_dimensions[1].height = 36
    ws.merge_cells(start_row=2, start_column=1, end_row=2, end_column=width)
    ws["A2"] = subtitle
    ws["A2"].font = Font(name="Aptos", color=NAVY, italic=True)
    ws["A2"].alignment = Alignment(wrap_text=True, vertical="center")
    ws.row_dimensions[2].height = 31
    for column in range(1, width + 1):
        ws.column_dimensions[col(column)].width = 17


def table(ws, name, start, headers, records, formats=None):
    for row_index, row in enumerate([headers, *records], start):
        for column, value in enumerate(row, 1):
            cell = ws.cell(row_index, column, value)
            if row_index == start:
                cell.font = Font(bold=True, color=WHITE)
                cell.fill = fill(NAVY)
                cell.alignment = Alignment(wrap_text=True, vertical="center")
            elif formats and formats[column - 1]:
                cell.number_format = formats[column - 1]
    end = start + len(records)
    obj = Table(displayName=name, ref=f"A{start}:{col(len(headers))}{end}")
    obj.tableStyleInfo = TableStyleInfo(name="TableStyleMedium2", showRowStripes=True)
    ws.add_table(obj)
    ws.row_dimensions[start].height = 32
    return end


def sheet_range(ws, start, end, column):
    return Reference(ws, min_col=column, min_row=start, max_row=end)


def chart(ws, source, anchor, title, header, end, values, category=1, kind="column", percent=False, dates=False):
    plot = LineChart() if kind == "line" else BarChart()
    if kind == "bar":
        plot.type = "bar"
    if dates:
        plot.x_axis = DateAxis(axId=10, crossAx=100)
        plot.x_axis.number_format = "mmm yy"
        plot.x_axis.majorTimeUnit = "months"
        plot.x_axis.majorUnit = 6
    plot.x_axis.axPos = "l" if kind == "bar" else "b"
    plot.y_axis.axPos = "b" if kind == "bar" else "l"
    plot.title = title
    plot.style = 10
    plot.width, plot.height = 18, 9
    plot.legend = None
    plot.visible_cells_only = False
    plot.display_blanks = "gap"
    plot.y_axis.numFmt = "0%" if percent else "#,##0"
    plot.add_data(sheet_range(source, header, end, values), titles_from_data=True)
    category_range = sheet_range(source, header + 1, end, category)
    if dates:
        plot.set_categories(category_range)
    else:
        plot.series[0].cat = AxDataSource(strRef=StrRef(f=str(category_range)))
    if kind == "line":
        plot.series[0].graphicalProperties.line.solidFill = TEAL
        plot.series[0].graphicalProperties.line.width = 26000
    else:
        plot.series[0].graphicalProperties.solidFill = TEAL
        if kind == "bar":
            plot.x_axis.scaling.orientation = "maxMin"
    ws.add_chart(plot, anchor)


def scale(ws, cells):
    ws.conditional_formatting.add(cells, ColorScaleRule(start_type="min", start_color="F5DCDD",
        mid_type="percentile", mid_value=50, mid_color=WHITE, end_type="max", end_color="9ACFC7"))


def formula(source, field, index):
    ref = f"INDEX({source}[{field}],{index})"
    return f'=IF(ISBLANK({ref}),"",{ref})'


def detail_rows(source, rows, fields, key, sort=None, limit=None):
    indexes = list(enumerate(rows, 1))
    if sort:
        indexes.sort(key=lambda item: (-item[1][sort], item[1][key]))
    return [[formula(source, field, index) for field in fields] for index, _ in indexes[:limit]]


def build_sources(wb, batch):
    for name, (sheet, source, columns, _) in DATASETS.items():
        ws = wb.create_sheet(sheet)
        heading(ws, f"{name}.csv | {batch.path.name} | Percentages stored as Excel fractions.", len(columns))
        ws.sheet_properties.tabColor = TEAL
        records = [[excel_value(field, row[field]) for field in columns] for row in batch.rows[name]]
        table(ws, source, 4, list(columns), records,
              [fmt(field) if field not in ("dimension", "dimension_name", "period_kind", "purchase_frequency", "is_complete")
               else None for field in columns])
        for index, field in enumerate(columns, 1):
            ws.column_dimensions[col(index)].width = min(36, max(16, len(field) + 3,
                                                                34 if field == "dimension_name" else 0))
        # Treat any source string as text even when it starts with an Excel formula marker.
        for row in ws.iter_rows(min_row=5):
            for cell in row:
                if isinstance(cell.value, str):
                    cell.data_type = "s"


def sales_trends(ws, batch):
    heading(ws, FINANCIAL_NOTE, 14)
    ws.column_dimensions["A"].width = 27
    sections = {}
    for name, source, start in (("monthly_performance", "MonthlySource", 5),
                                ("quarterly_performance", "QuarterlySource", 47)):
        rows = batch.rows[name]
        records = [
            [formula(source, "report_period", index),
             f'=IF(INDEX({source}[is_complete],{index}),"Complete","Partial or missing")',
             *(formula(source, field, index) for field in ("net_sales", "orders", "average_order_value"))]
            for index in range(1, len(rows) + 1)
        ]
        end = table(ws, f"{source}Report", start,
                    ["Month" if start == 5 else "Quarter starting", "Extract coverage",
                     "Net merchandise sales", "Orders", "Average order value"], records,
                    [DATE, None, MONEY, COUNT, MONEY])
        sections[name] = start, end
    growth_rows = []
    growth_chart = []
    for i, row in enumerate(batch.rows["comparable_period_growth"], 1):
        label = "Full year" if row["period_kind"] == "calendar_year" else "Jan–Jun"
        growth_rows.append([label, formula("GrowthSource", "sales_year", i),
            f'=IF(INDEX(GrowthSource[is_complete],{i}),"Complete","Partial")',
            formula("GrowthSource", "net_sales", i), formula("GrowthSource", "previous_comparable_net_sales", i),
            formula("GrowthSource", "yoy_growth_pct", i)])
        if row["yoy_growth_pct"] is not None:
            growth_chart.append([f"{label} {row['sales_year']}", formula("GrowthSource", "yoy_growth_pct", i)])
    table(ws, "GrowthReport", 64, ["Comparison window", "Year", "Extract coverage",
          "Net merchandise sales", "Prior period sales", "Growth"], growth_rows,
          [None, "0", None, MONEY, MONEY, PCT])
    ws["A74"] = "Blank growth means no equivalent complete prior window or a zero prior denominator."
    end = table(ws, "ComparableChartData", 76, ["Comparable window", "Growth"], growth_chart, [None, PCT])
    monthly, quarterly = sections.values()
    chart(ws, ws, "G5", "Monthly net merchandise sales", *monthly, 3, kind="line", dates=True)
    chart(ws, ws, "G23", "Monthly distinct orders", *monthly, 4, kind="line", dates=True)
    chart(ws, ws, "G41", "Quarterly net merchandise sales", *quarterly, 3, dates=True)
    chart(ws, ws, "G59", "Monthly average order value", *monthly, 5, kind="line", dates=True)
    return monthly, (76, end)


PRODUCT_FIELDS = ("dimension_name", "net_sales", "units", "sales_contribution_pct", "covered_net_sales",
                  "estimated_standard_cogs", "estimated_gross_profit", "estimated_gross_margin_pct",
                  "sales_cost_coverage_pct")
TERRITORY_FIELDS = ("dimension_name", "net_sales", "orders", "average_order_value", "purchasing_accounts",
                    "estimated_gross_profit", "estimated_gross_margin_pct", "sales_cost_coverage_pct",
                    "sales_contribution_pct")


def ranked_table(ws, name, source, rows, start, fields, label, limit=None):
    return table(ws, name, start, [label, *(LABELS[f] for f in fields[1:])],
                 detail_rows(source, rows, fields, "dimension_id", "net_sales", limit),
                 [None, *(fmt(f) for f in fields[1:])])


def product_performance(ws, batch):
    heading(ws, f"Top 10 products by net sales and all categories. {FINANCIAL_NOTE}")
    ws.column_dimensions["A"].width = 34
    top_end = ranked_table(ws, "TopProductReport", "ProductSource", batch.rows["product_performance"],
                           5, PRODUCT_FIELDS, "Top product", 10)
    end = ranked_table(ws, "CategoryReport", "CategorySource", batch.rows["category_performance"],
                       19, PRODUCT_FIELDS, "Category")
    for cells in (f"B6:B{top_end}", f"B20:B{end}", f"G20:G{end}", f"H20:H{end}"):
        scale(ws, cells)
    for anchor, title, value in (("A27", "Category net merchandise sales", 2),
                                  ("H27", "Category estimated gross profit", 7),
                                  ("A45", "Category estimated gross margin", 8)):
        chart(ws, ws, anchor, title, 19, end, value, percent=value == 8)
    return 19, end


def territory_performance(wb, ws, batch):
    heading(ws, FINANCIAL_NOTE)
    ws.column_dimensions["A"].width = 34
    rows = batch.rows["territory_performance"]
    wb.defined_names.add(DefinedName("TerritoryNames", attr_text=f"'Data_Territories'!$D$5:$D${4+len(rows)}"))
    ws["A4"], ws["B4"] = "Select territory", max(rows, key=lambda r: r["net_sales"])["dimension_name"]
    ws["B4"].fill = fill(PALE)
    selector = DataValidation(type="list", formula1="TerritoryNames", showErrorMessage=True,
                              errorTitle="Choose a territory", error="Use a territory from the list.")
    ws.add_data_validation(selector)
    selector.add("B4")
    for i, field in enumerate(TERRITORY_FIELDS[1:], 6):
        ws.cell(i, 1, LABELS[field])
        lookup = f"INDEX(TerritorySource[{field}],MATCH($B$4,TerritorySource[dimension_name],0))"
        ws.cell(i, 2, f'=IFERROR(IF(ISBLANK({lookup}),"",{lookup}),"")').number_format = fmt(field)
    end = ranked_table(ws, "TerritoryReport", "TerritorySource", rows, 16, TERRITORY_FIELDS, "Territory")
    for column in ("B", "D", "G", "H"):
        scale(ws, f"{column}17:{column}{end}")
    chart(ws, ws, "A30", "Territory net merchandise sales", 16, end, 2, kind="bar")
    chart(ws, ws, "H30", "Territory average order value", 16, end, 4, kind="bar")
    return 16, end


def customer_segments(ws, batch):
    heading(ws, "Purchase frequency groups count recorded orders per account. They are analytical groupings, with no lifecycle or churn inference.")
    ws.column_dimensions["A"].width = 27
    for i, (label, value) in enumerate([
        ("Total customer accounts", "=SUM(CustomerSource[accounts])"),
        ("Purchasing accounts", "=SUM(CustomerSource[purchasing_accounts])"),
        ("Accounts with no orders", '=SUMIFS(CustomerSource[accounts],CustomerSource[purchase_frequency],"No orders")')
    ], 4):
        ws.cell(i, 1, label)
        ws.cell(i, 2, value).number_format = COUNT
    rows = batch.rows["customer_segments"]
    order = ["No orders", "One-time", "Repeat", "Frequent"]
    indexes = {r["purchase_frequency"]: i for i, r in enumerate(rows, 1)}
    metrics = ("accounts", "orders", "net_sales", "sales_contribution_pct", "average_order_value")
    descriptions = ["0 recorded orders", "1 order", "2–4 orders", "5 or more orders"]
    records = [[formula("CustomerSource", "purchase_frequency", indexes[name]), note,
                *(formula("CustomerSource", field, indexes[name]) for field in metrics)]
               for name, note in zip(order, descriptions)]
    end = table(ws, "FrequencyReport", 9, ["Segment", "Definition", "Accounts", "Orders",
          *(LABELS[f] for f in metrics[2:])], records, [None, None, COUNT, COUNT, MONEY, PCT, MONEY])
    chart(ws, ws, "A16", "Customer accounts by purchase frequency", 9, end, 3)
    chart(ws, ws, "H16", "Net merchandise sales by purchase frequency", 9, end, 5)


def executive(ws, batch, trends, monthly, growth, products, category, territories, territory):
    heading(ws, FINANCIAL_NOTE, 16)
    fields = ("net_sales", "orders", "units", "purchasing_accounts", "average_order_value",
              "estimated_gross_profit", "estimated_gross_margin_pct", "sales_cost_coverage_pct")
    for i, field in enumerate(fields):
        row, column = 4 + (i // 4) * 3, (i % 4) * 4 + 1
        ws.merge_cells(start_row=row, start_column=column, end_row=row, end_column=column + 3)
        ws.merge_cells(start_row=row + 1, start_column=column, end_row=row + 1, end_column=column + 3)
        label = ws.cell(row, column, LABELS[field])
        label.fill, label.font = fill(NAVY), Font(color=WHITE, bold=True, size=11)
        value = ws.cell(row + 1, column, formula("KpiSource", field, 1))
        value.fill, value.font = fill(PALE), Font(color=NAVY, bold=True, size=23)
        value.alignment, value.number_format = Alignment(horizontal="left"), fmt(field)
        ws.row_dimensions[row + 1].height = 34
    categories, territory_rows = batch.rows["category_performance"], batch.rows["territory_performance"]
    category_leader = max(categories, key=lambda r: r["net_sales"])["dimension_name"]
    territory_leader = max(territory_rows, key=lambda r: r["net_sales"])["dimension_name"]
    order_leader = max(territory_rows, key=lambda r: r["orders"])["dimension_name"]
    margin_leader = max((r for r in categories if r["estimated_gross_margin_pct"] is not None),
                        key=lambda r: r["estimated_gross_margin_pct"])
    observations = [
        f"{category_leader} led category net sales. {margin_leader['dimension_name']} led estimated margin on covered sales ({margin_leader['estimated_gross_margin_pct']:.2f}%).",
        f"{territory_leader} led territory net sales. {order_leader} led territory order volume.",
        "Extract covers May 31, 2011 through June 30, 2014. Growth uses equivalent complete windows."
    ]
    for i, observation in enumerate(observations, 10):
        ws.merge_cells(start_row=i, start_column=1, end_row=i, end_column=16)
        ws.cell(i, 1, observation).font = Font(color=NAVY)
    chart(ws, trends, "A15", "Monthly net merchandise sales", *monthly, 3, kind="line", dates=True)
    chart(ws, trends, "H15", "Comparable-period net sales growth", *growth, 2, percent=True)
    chart(ws, products, "A33", "Net sales by category", *category, 2)
    chart(ws, territories, "H33", "Net sales by territory", *territory, 2, kind="bar")


def validation_sheet(ws, batch):
    heading(ws, "Recalculate in Excel. Review each automated result, then record your own status and notes. Source-only comparisons do not reconstruct distinct counts.", 11)
    widths = (14, 38, 45, 21, 23, 18, 18, 16, 18, 18, 34)
    for index, width in enumerate(widths, 1):
        ws.column_dimensions[col(index)].width = width
    checks = []

    def add(metric, source, expected, actual, kind="money"):
        tolerances = {"money": 0.000001, "count": 0, "pct": 0.0000000001}
        checks.append((metric, source, expected, actual, tolerances[kind],
                       {"money": "#,##0.000000", "count": COUNT, "pct": "0.000000%"}[kind]))

    def overall(field):
        return f"INDEX(KpiSource[{field}],1)"

    dimensions = ("MonthlySource", "QuarterlySource", "ProductSource", "CategorySource",
                  "TerritorySource", "CustomerSource")
    add("Net merchandise sales", "Overall export vs gross less discounts", overall("net_sales"),
        "SUM(KpiSource[gross_merchandise_sales])-SUM(KpiSource[line_discounts])")
    for source, label in zip(dimensions, ("Monthly", "Quarterly", "Product", "Category", "Territory", "Segment")):
        add(f"{label} net sales", f"Overall export vs {source} sum", overall("net_sales"), f"SUM({source}[net_sales])")
        add(f"{label} units sold", f"Overall export vs {source} sum", overall("units"), f"SUM({source}[units])", "count")
    add("Distinct orders", "Source-only comparison with dashboard card", overall("orders"), "'Executive Summary'!E5", "count")
    add("Orders across disjoint months", "Overall export vs monthly order sum", overall("orders"),
        "SUM(MonthlySource[orders])", "count")
    add("Average order value", "Overall export vs net sales / distinct orders", overall("average_order_value"),
        "IFERROR(SUM(MonthlySource[net_sales])/SUM(MonthlySource[orders]),NA())")
    no_orders = 'SUMIFS(CustomerSource[accounts],CustomerSource[purchase_frequency],"No orders")'
    add("Total customer accounts", "Disjoint population counts", sum(r["accounts"] for r in batch.rows["customer_segments"]),
        "'Customer Segments'!B4", "count")
    add("Purchasing and no-order population", "Designated segments and overall purchasers",
        "SUM(CustomerSource[accounts])", f'{overall("purchasing_accounts")}+{no_orders}', "count")
    add("Purchasing accounts", "Overall distinct vs disjoint segment counts", overall("purchasing_accounts"),
        "SUM(CustomerSource[purchasing_accounts])", "count")
    add("Covered and uncovered sales", "Overall export vs covered + uncovered", overall("net_sales"),
        "SUM(CategorySource[covered_net_sales])+SUM(CategorySource[uncovered_net_sales])")
    add("Estimated gross profit", "Overall export vs covered sales less COGS", overall("estimated_gross_profit"),
        "SUM(CategorySource[covered_net_sales])-SUM(CategorySource[estimated_standard_cogs])")
    add("Weighted estimated gross margin", "Overall export vs weighted category amounts", overall("estimated_gross_margin_pct"),
        "IFERROR(SUM(CategorySource[estimated_gross_profit])/SUM(CategorySource[covered_net_sales]),NA())", "pct")
    add("Cost coverage by sales", "Overall export vs covered / total sales", overall("sales_cost_coverage_pct"),
        "IFERROR(SUM(CategorySource[covered_net_sales])/SUM(CategorySource[net_sales]),NA())", "pct")
    add("Cost coverage by lines", "Overall export vs matched / total lines", overall("line_cost_coverage_pct"),
        "IFERROR(SUM(CategorySource[covered_lines])/SUM(CategorySource[order_lines]),NA())", "pct")

    def aggregate(source, field, label):
        return f'SUMIFS({source}[{field}],{source}[dimension_name],"{label}")'

    for label, source, metric, numerator, denominator, kind in (
        ("Central", "TerritorySource", "average_order_value", "net_sales", "orders", "money"),
        ("Accessories", "CategorySource", "estimated_gross_margin_pct", "estimated_gross_profit", "covered_net_sales", "pct"),
        ("Bikes", "CategorySource", "estimated_gross_profit", "covered_net_sales", None, "money"),
    ):
        top = aggregate(source, numerator, label)
        actual = (f"IFERROR({top}/{aggregate(source, denominator, label)},NA())" if denominator
                  else f'{top}-{aggregate(source, "estimated_standard_cogs", label)}')
        add(f"{label} {LABELS[metric].lower()}", f"{source} amount or ratio recalculation",
            aggregate(source, metric, label), actual, kind)
    for index, row in enumerate(batch.rows["comparable_period_growth"], 1):
        if row["yoy_growth_pct"] is None:
            continue
        year = row["sales_year"]
        months = 12 if row["period_kind"] == "calendar_year" else 6

        def sum_window(start):
            return (f'SUMIFS(MonthlySource[net_sales],MonthlySource[report_period],">="&DATE({start},1,1),'
                    f'MonthlySource[report_period],"<"&DATE({start},{months + 1},1))')

        add(f"{year} {row['period_kind'].replace('_', ' ')} growth",
            "Growth export vs equivalent monthly sales windows", f"INDEX(GrowthSource[yoy_growth_pct],{index})",
            f"IFERROR({sum_window(year)}/{sum_window(year - 1)}-1,NA())", "pct")
    add("Complete months", "Aggregate records with complete coverage",
        sum(r["is_complete"] for r in batch.rows["monthly_performance"]),
        "COUNTIFS(MonthlySource[is_complete],TRUE)", "count")
    for name, (_, source, _, _) in DATASETS.items():
        add(f"{source} row count", f"manifest.json | {name}.csv rows", len(batch.rows[name]),
            f"ROWS({source}[#Data])", "count")

    records = []
    for row, (metric, source, expected, actual, tolerance, _) in enumerate(checks, 6):
        records.append([f"QA-{row-5:02d}", metric, source, f"={expected}" if isinstance(expected, str) else expected,
            f"={actual}", f"=E{row}-D{row}", f"=ABS(F{row})", tolerance,
            f'=IFERROR(IF(AND(ISNUMBER(D{row}),ISNUMBER(E{row}),G{row}<=H{row}),"PASS","FAIL"),"FAIL")',
            "Pending", None])
    end = table(ws, "ValidationReport", 5,
        ["Validation ID", "Business metric", "Source reference", "Expected source value", "Excel calculation",
         "Signed difference", "Absolute difference", "Tolerance", "Automated status", "Reviewer status",
         "Reviewer notes"], records)
    for row, (*_, number_format) in enumerate(checks, 6):
        for column in range(4, 9):
            ws.cell(row, column).number_format = number_format
    selector = DataValidation(type="list", formula1='"Pending,Pass,Fail,Investigate"', allow_blank=False,
                              showErrorMessage=True, errorTitle="Invalid review status", error="Select a listed review status.")
    ws.add_data_validation(selector)
    selector.add(f"J6:J{end}")
    statuses = (("PASS", "DDF1E6"), ("FAIL", "FDE2E2"), ("Pending", "FCECCB"), ("Investigate", "FCECCB"))
    for value, color in statuses:
        ws.conditional_formatting.add(f"I6:J{end}", FormulaRule(formula=[f'I6="{value}"'], fill=fill(color)))


def build_workbook(batch):
    workbook = Workbook()
    workbook.remove(workbook.active)
    workbook.calculation = CalcProperties(calcMode="auto", fullCalcOnLoad=True, forceFullCalc=True)
    summary, trends, products, territories, customers, validation = (
        workbook.create_sheet(name) for name in MANAGEMENT
    )
    build_sources(workbook, batch)
    monthly, growth = sales_trends(trends, batch)
    category = product_performance(products, batch)
    territory = territory_performance(workbook, territories, batch)
    customer_segments(customers, batch)
    validation_sheet(validation, batch)
    executive(summary, batch, trends, monthly, growth, products, category, territories, territory)
    return workbook


def main():
    from src.validate_excel_report import validate_workbook

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--batch", type=Path, help="Validated reporting batch directory. Defaults to the latest.")
    parser.add_argument("--output", type=Path, help=f"Output file. Defaults to <batch>/{FILENAME}.")
    args = parser.parse_args()
    temporary = None
    try:
        batch = load_batch(args.batch)
        checks = reconcile(batch)
        output = (args.output or batch.path / FILENAME).resolve()
        require(output.suffix.lower() == ".xlsx", "Workbook output must end in .xlsx.")
        output.parent.mkdir(parents=True, exist_ok=True)
        with NamedTemporaryFile(prefix=".excel-", suffix=".xlsx", dir=output.parent, delete=False) as staging:
            temporary = Path(staging.name)
        workbook = build_workbook(batch)
        workbook.save(temporary)
        result = validate_workbook(temporary, batch, expected=workbook)
        os.replace(temporary, output)
        print(f"Workbook published locally: {output}")
        print(f"{checks} source comparisons passed. {result}")
    except (OSError, ValueError, KeyError, TypeError, InvalidOperation) as error:
        parser.exit(1, f"Excel generation failed: {error}\n")
    finally:
        if temporary is not None and temporary.exists():
            temporary.unlink()


if __name__ == "__main__":
    main()
