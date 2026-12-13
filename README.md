# Enterprise Sales & Performance Analytics

A portfolio case study examining historical sales and estimated profitability for Adventure Works Cycles, a fictional multinational manufacturer and retailer. The analysis uses the AdventureWorks 2014 OLTP sample from May 2011 through June 2014.

## Business objectives

- Track sales and order volume over comparable periods.
- Compare product, category and territory performance.
- Describe customer purchase frequency and estimate profitability where historical standard costs are available.

## Technical architecture

PostgreSQL stores eight source tables and exposes reporting views built from one row per shipped order line. SQL reconciles merchandise sales to source order subtotals and matches historical standard costs by product and effective date. Python independently checks key metrics with decimal arithmetic and prepares aggregate CSVs. Bash runs validation before local export.

**Implemented** — PostgreSQL, SQL, Python, Bash, and a reproducible Excel management workbook.

**Planned deliverable** — Tableau dashboard.

## Key results

| Metric | Verified value |
| --- | ---: |
| Orders | 31,465 |
| Units sold | 274,914 |
| Purchasing accounts | 19,119 |
| Net merchandise sales | 109,846,381.40 |
| Average order value | 3,491.07 |
| Estimated standard COGS | 97,257,907.95 |
| Estimated gross margin on cost-covered sales | 11.43% |

Amounts use source monetary units. Gross margin is a standard-cost estimate conditional on currency compatibility.

- Bikes led category net sales and estimated gross profit. Accessories had the highest estimated gross margin.
- Southwest led territory net sales, while Central had the highest average order value.
- Net merchandise sales increased 30.12% from calendar year 2012 to 2013. Comparing January–June with the same prior-year window, sales increased 8.39% in 2013 and 7.40% in 2014. [Exploratory findings](docs/exploratory_analysis.md) · [KPI evidence](docs/kpi_validation.md)

## Excel management reporting

The local Excel workbook includes an executive dashboard, sales trends, product and territory performance, purchase-frequency segments, and a KPI reconciliation sheet backed by eight source tabs. Structured formulas and a territory selector support management review. Python independently checks the source aggregates and workbook structure. Manual financial reconciliation and visual review are complete. [Workbook structure and QA](docs/excel_reporting.md)

## Data quality and limitations

All 61 import checks, 20 SQL KPI checks and 19 independent Python comparisons passed. The largest order-level subtotal difference was 0.00005 source monetary units. Historical standard costs match 99.95% of lines and 99.97% of net merchandise sales.

The extract has partial calendar years. Historical costs are estimates, and the source does not establish a confirmed consolidated currency or actual accounting profit. Raw files, generated CSVs and the data-filled workbook stay local because redistribution terms for the bundled snapshot remain unresolved. [Source provenance](docs/data_sources.md)

## Reproduce the workflow

1. Retrieve the pinned data and load the eight tables into PostgreSQL. [Source retrieval](docs/data_sources.md) · [Database setup](docs/database_setup.md)
2. Create the Python environment from `requirements.txt` and install the reporting views. [Reporting workflow](docs/reporting_workflow.md)
3. Run `bash scripts/refresh_reports.sh` to validate and generate eight local aggregate CSVs and a manifest.
4. Run `.venv/bin/python -m src.generate_excel_report` and `.venv/bin/python -m src.validate_excel_report`. [Excel instructions](docs/excel_reporting.md)

| Path | Contents |
| --- | --- |
| `sql/` | Schema, import, exploration, reporting views and validation |
| `src/`, `scripts/` | Python cross-validation, CSV and Excel generation, plus Bash refresh |
| `docs/` | Business questions, provenance, schema, KPI definitions and validation |
| `data/raw/`, `data/processed/` | Local source files and reporting batches |
