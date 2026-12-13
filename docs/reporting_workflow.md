# Reporting workflow

## Prepare the local environment

Use the eight-table database from the [setup guide](database_setup.md). The reference run used macOS, PostgreSQL 17.12, Python 3.14 and Bash. Use a Python environment with wheels available for the pinned dependencies. Run from the repository root.

```bash
python3 -m venv .venv
.venv/bin/python -m pip install -r requirements.txt
export PGDATABASE=adventureworks_analytics
# If using TCP, set PGHOST=localhost. Set PGPORT or PGUSER as needed.
psql -X -w --single-transaction -f sql/06_reporting_views.sql
bash scripts/refresh_reports.sh
```

Use the local PostgreSQL role and normal libpq connection settings. For password authentication, configure a protected local password file outside the repository. The refresh uses `PGDATABASE`, standard libpq variables, and `REPORTING_PYTHON` if the Python executable differs from `.venv/bin/python`. It checks dependencies and connectivity. View installation uses `CREATE OR REPLACE VIEW` and requires ownership of the reporting views. The import, practice view, roles and source tables are outside the refresh.

## Validation and publication

The shell runs the 61 import checks followed by 20 KPI checks. Python independently validates 19 values from source records, then reads exports in that same repeatable-read, read-only transaction. The intended input is the pinned static snapshot. The shell uses separate SQL validation transactions. Run the workflow after source loading has completed.

The project owner manually verified the refresh with `PSQL_PAGER=cat bash scripts/refresh_reports.sh` after terminal pagination interrupted the original command. The refresh now passes `-P pager=off` to every `psql` call. A follow-up terminal run of `bash scripts/refresh_reports.sh` completed without keyboard input or pager environment overrides. All 100 checks and comparisons passed and eight reports were generated.

For diagnostics, `psql -X -w -f sql/05_kpi_calculations.sql` shows reconciliation and `.venv/bin/python -m src.validate_kpis` runs Python validation alone. The export module enforces Python validation even when invoked directly. Use the shell for the full SQL gate.

Each successful run publishes one new timestamped, local batch under `data/processed/reporting/`. CSVs are staged in a private sibling directory and the entire batch is renamed into place after validation and successful writes. A failed run exits nonzero and preserves previous batches. The JSON manifest lists filenames, row counts, UTC generation time, monetary basis and Python validation status. The shell output records SQL validation. Both the CSVs and manifest stay local under the Git ignore rule.

## Views and output grains

| View in `analytics` | Grain | CSV and observed rows |
| --- | --- | --- |
| `vw_sales_detail` | One shipped order line, keyed by order and line ID | — |
| `vw_order_performance` | One shipped order with source subtotal and line aggregates | — |
| `vw_performance_rollup` | One record per dimension bucket, plus the overall total | — |
| `vw_reporting_calendar` | One record per month or quarter, including gaps | — |
| `vw_overall_kpis` | One snapshot | `overall_kpis.csv`, 1 |
| `vw_monthly_performance` | One calendar month | `monthly_performance.csv`, 38 |
| `vw_quarterly_performance` | One calendar quarter | `quarterly_performance.csv`, 13 |
| `vw_product_performance` | One sold product | `product_performance.csv`, 266 |
| `vw_category_performance` | One category on sold lines, with a NULL ID for unknown | `category_performance.csv`, 4 |
| `vw_territory_performance` | One order territory, with a NULL ID for unknown | `territory_performance.csv`, 10 |
| `vw_customer_segments` | One purchase-frequency segment across all accounts | `customer_segments.csv`, 4 |
| `vw_comparable_period_growth` | One year per window, complete-year or January–June | `comparable_period_growth.csv`, 8 |

Reports contain aggregate data only. Dates use ISO format, numeric decimals are written without float conversion, and missing values are blank. Monthly and quarterly charts should use `report_period`, including gaps, and disclose `is_complete`. Import monetary columns using source-unit formatting. Use the additive sales, covered-sales, estimated COGS and profit fields to recalculate weighted profitability. Orders and purchasing-account counts can overlap across product, category and time slices. Recompute distinct counts at the requested grain rather than summing overlapping buckets.

If view validation fails, check that the reporting views were installed in the configured database and inspect failing check names. A CSV batch appears only after validation and export finish. [Validation evidence](kpi_validation.md) · [Metric definitions](kpi_definitions.md)

## Excel management workbook

After a successful CSV refresh, run `.venv/bin/python -m src.generate_excel_report` and `.venv/bin/python -m src.validate_excel_report`. This separate step uses OpenPyXL and needs no connection to Microsoft Excel. The workbook is written inside the latest batch by default and is ignored by Git. Open it in desktop Excel for recalculation and manual sign-off. The Day 5 final audit verified all 39 Excel reconciliation formulas on a temporary copy and preserved the reviewed workbook. [Excel workflow and review checklist](excel_reporting.md)
