# Excel management reporting

The workbook turns a validated AdventureWorks export into an executive dashboard, five management reports, and eight inspectable source tabs. All money values use source monetary units. Estimated profitability uses effective-dated historical standard costs only where a unique match exists, and remains conditional on currency compatibility.

## Reproduce on macOS

Run from the repository root after configuring PostgreSQL as described in the [reporting workflow](reporting_workflow.md).

```bash
.venv/bin/python -m pip install -r requirements.txt
bash scripts/refresh_reports.sh
.venv/bin/python -m src.generate_excel_report
.venv/bin/python -m src.validate_excel_report
```

By default, the generator and validator select the latest published batch directory and use `enterprise_sales_management_report.xlsx` inside it. A newer invalid batch causes an error instead of falling back to older data. Pin the input batch for repeat runs, and use a separate output path to preserve an existing reviewed copy.

```bash
batch="data/processed/reporting/<batch-id>"
workbook="$batch/enterprise_sales_management_report.xlsx"
.venv/bin/python -m src.generate_excel_report --batch "$batch" --output "$workbook"
.venv/bin/python -m src.validate_excel_report --batch "$batch" --workbook "$workbook"
```

The generator verifies the aggregate manifest, row counts, exact column contract, IDs, typed values and source reconciliation before building the workbook. The manifest records the Python validation status. The upstream log records the 61 import and 20 SQL KPI checks. Generation validates the saved file before atomically publishing it. The standalone validator checks the initial generated workbook against the same source batch. Run that validator before adding review notes or changing selections. A refresh still produces CSVs only and requires no Excel installation.

## Worksheet inventory

| Worksheet | Purpose |
| --- | --- |
| Executive Summary | Eight linked KPI cards, four charts, and observed management findings |
| Sales Trends | Monthly sales, orders and order value, quarterly sales, and equivalent-period growth with coverage flags |
| Product Performance | Ten leading products by net sales, category economics, and estimated profit and margin comparisons |
| Territory Performance | All ten territories, an interactive selector, and sales and order value comparisons |
| Customer Segments | Account counts, sales, contribution, orders and order value by purchase frequency |
| KPI Validation | Formula-linked comparisons, differences, tolerances, and Pending manual status and notes |
| Data_KPIs | Authoritative overall totals, coverage and ratio components |
| Data_Monthly | Monthly results and extract completeness |
| Data_Quarterly | Quarterly results and extract completeness |
| Data_Products | All sold products and their sales and cost coverage |
| Data_Categories | Category sales, costs, and estimated profitability |
| Data_Territories | Territory results used by the selector and comparisons |
| Data_Customers | Disjoint purchase-frequency groups, including accounts without recorded orders |
| Data_Growth | Annual and January–June comparisons with unavailable growth left blank |

The supporting tabs preserve Excel numeric, Boolean and date types. Export percentages are divided by 100 for Excel percent formatting. Structured references connect reports and formula checks to the source tables. The territory dropdown uses a named range and `INDEX/MATCH`, with no dependency on XLOOKUP. Rankings use exact source sales with a product or dimension ID tie-breaker when the workbook is generated. Rerun the generator to refresh rankings from changed data.

## Manual financial review status

The project owner reviewed the executive dashboard, financial KPIs, all 39 reconciliation checks, and the visual presentation in Excel and confirmed satisfactory results. The existing local workbook records Pass for all 39 manual reviewer statuses. The saved file had no populated formula caches at the time of the status edit, and the edit preserved that state. The final audit recalculated a temporary copy in desktop Excel. All 39 automated reconciliation formulas returned PASS. Programmatic changes to the territory input returned the expected Central and Canada metrics, including average order values of 20,542.88 and 4,021.58. Manual dropdown interaction and other unreported functional checks remain unconfirmed. Newly generated workbooks start with Pending reviewer statuses.

## Validation and review checklist

The reference run passed **100 upstream checks**, **3,445 Decimal-based source comparisons**, and structural checks on **14 sheets, 17 tables, 742 formulas and 15 charts**. The 39 reconciliation rows all start at Pending. The workbook recalculates on open in Microsoft Excel. Python verifies structure and numeric inputs independently, while Excel calculates workbook formulas and the reviewer signs off.

1. **Open and recalculate.** Open the local file in desktop Excel and set **Formulas → Calculation Options → Automatic**. Use **Formulas → Calculate Now** before reviewing results. Look for formula errors including `#REF!`, `#DIV/0!`, `#VALUE!`, `#NAME?`, and `#N/A`. Growth periods with no valid comparison and zero-order AOV should display blanks.
2. **Check the Executive Summary.** Expect net sales 109,846,381.40, 31,465 orders, 274,914 units, 19,119 purchasing accounts, and average order value 3,491.07. Covered sales are 109,809,274.18, estimated standard COGS is 97,257,907.95, and estimated gross profit is 12,551,366.22. Estimated gross margin is 11.43%, with costs covering 99.9472% of lines and 99.9662% of net sales. The dashboard rounds coverage to two percentage decimals.
3. **Check dates and charts.** Compare chart values and labels with adjacent report tables. May 2011 and Q2 2011 have partial coverage. Check 30.12% for calendar 2013 vs. 2012, 8.39% for January–June 2013 vs. 2012, and 7.40% for January–June 2014 vs. 2013. Calendar 2011 and 2014 are partial. Check that every series shows the correct reporting grain.
4. **Check rankings and selector.** Verify Bikes leads category sales and estimated gross profit, and Accessories leads estimated margin at about 49.88%. In Territory Performance, select Central and Canada and verify average order values of 20,542.88 and 4,021.58. Check Southwest leads sales and Australia leads orders. Trace Germany's 64 missing cost lines to Data_Territories.
5. **Check the customer population.** There are 19,820 accounts, including 701 without orders and 407 with five or more orders. Frequency groups describe recorded orders and do not establish lifecycle status. Check that the no-orders segment has no average order value.
6. **Complete KPI Validation.** Review the expected value, Excel value, signed and absolute differences, and automated status. Count tolerances are zero. Monetary checks allow 0.000001 source units to accommodate spreadsheet precision. Percentage ratios allow 0.0000000001 in fraction units. Set your own status to Pass, Fail, or Investigate, and record the affected source, values or formula and follow-up in Reviewer Notes. Source-only checks confirm values or links. Distinct counts should never be summed across overlapping product categories, products or customer time slices.

The workbook and CSVs stay local due to unresolved redistribution terms. Formula caches and chart rendering require Excel confirmation. Workbook changes and recalculation do not replace SQL or Python validation. [KPI definitions](kpi_definitions.md) · [KPI evidence](kpi_validation.md)
