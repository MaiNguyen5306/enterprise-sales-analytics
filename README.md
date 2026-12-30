# Enterprise sales and performance analytics

**Where should Adventure Works focus its sales, merchandising, and profitability reviews?**

Bikes generated **86.17% of net merchandise sales**, while Accessories had the highest estimated gross margin at **49.88%**. Territory rankings also depended on the measure. Australia led order volume, Central led average order value, and Southwest led net sales. These differences define where to investigate demand, order mix, and standard costs before changing commercial targets.

| Net merchandise sales | Distinct orders | Units sold | Purchasing accounts | Average order value | Estimated gross margin |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 109,846,381.40 | 31,465 | 274,914 | 19,119 | 3,491.07 | 11.43% |

![Six executive KPI cards with net merchandise sales, orders, units, purchasing accounts, average order value, and estimated gross margin.](figures/01_executive_overview.png)

The AdventureWorks 2014 OLTP sample covers shipped orders from May 31, 2011 through June 30, 2014. Money is shown in **source monetary units**. Estimated margin is based on cost-covered sales and depends on a compatible currency basis for sales and costs.

## Sales rose 30.12% in the complete calendar-year comparison

January–June sales rose **8.39%** in 2013 and **7.40%** in 2014 versus the same months one year earlier. The line uses all 38 observed months and marks May 2011 as a partial month. Calendar years 2011 and 2014 are partial, and Q2 2011 is also partial. Growth uses equivalent complete windows. [Comparable-period rules](docs/kpi_validation.md#comparable-periods)

Net sales fell **99.09%** from May to June 2014, from **5,366,674.97** to **49,005.84** source units. PostgreSQL shows **939 orders across all 30 days** in June, with sales in Accessories and Clothing only. This is an observed anomaly in the extract. Its cause remains unverified.

![Monthly net merchandise sales across 38 observed months, with comparable-period growth, partial coverage, and the June 2014 decline labeled.](figures/02_sales_trends.png)

## Bikes accounted for 86.17% of net sales

Bikes generated **94.65 million** source units of net merchandise sales. Components contributed **10.74%**, Clothing **1.93%**, and Accessories **1.16%**. Changes in Bike sales would have the largest direct effect on the total at the observed mix.

![Treemap sized by net sales contribution across Bikes, Components, Clothing, and Accessories.](figures/03_category_sales.png)

## Australia led order volume while Central led average order value

Australia recorded **6,843 orders** at an average of **1,557.11** source units. Central averaged **20,542.88** across **385 orders**. Southwest led net merchandise sales at **24.18 million** across **6,224 orders**. Comparing order counts and average value together helps identify territories for a closer review of basket composition.

![Scatter plot of distinct order count and average order value across all ten sales territories.](figures/04_territory_performance.png)

## Frequent buyers were 2.1% of purchasers and placed 11.8% of orders

The **407 accounts** with five or more orders placed **3,714 orders**. One-time purchasers represented **60.9%** of purchasing accounts and placed **37.0%** of orders. Repeat purchasers with two to four orders made up **36.9%** of purchasing accounts and placed **51.2%** of orders. The comparison covers 19,119 purchasing accounts. Another 701 accounts had no recorded shipped orders. Frequency describes observed purchases within this extract.

![Two 100% stacked bars showing account and order shares for one-time, repeat, and frequent purchasers.](figures/05_customer_frequency.png)

## Accessories led estimated margin while Bikes led estimated profit

Accessories earned an estimated **49.88%** gross margin on cost-covered sales. Bikes had an estimated margin of **11.11%** and generated **10.52 million** source units of estimated gross profit, the most of any category. The overall estimate is **11.43%**, calculated as **12.55 million** estimated gross profit divided by **109.81 million** cost-covered net sales. Historical standard costs cover **99.9662%** of net merchandise sales. The 64 unmatched lines remain outside the profitability calculation. [Cost matching and validation](docs/kpi_validation.md#historical-cost-coverage)

![Category estimated gross margins on cost-covered sales with the 11.43% overall margin as a reference.](figures/06_estimated_profitability.png)

## Proposed actions for merchandising, sales, and customer teams

| Priority | Proposed action | Measure |
| --- | --- | --- |
| Protect the largest sales category | Review Bike availability, discount mix, and net sales monthly. Investigate departures from comparable-period trends. | Bike net sales, units, discount share, and cost coverage |
| Understand territory order economics | Compare order size, units, product mix, and discounting in Central, Australia, and Southwest before setting targets. | Median and average order value, units per order, and order count |
| Test repeat-purchase outreach | Pilot post-purchase outreach with a holdout group of first-time buyers and a fixed follow-up window. | Second-order rate and incremental sales within the same window |
| Assess accessory attachment | Test an accessory bundle after confirming cost-currency compatibility and baseline attachment rates. | Accessory attachment, covered gross profit per order, and returns where available |

## The Excel workbook supports management review

The local workbook includes an executive dashboard, sales trends, product and territory views, customer frequency, and a reconciliation sheet backed by eight source tabs. All 39 Excel reconciliation formulas passed, and the owner completed financial and visual review. Workbook screenshots and the data-filled workbook stay local while redistribution eligibility remains unresolved. [Excel workbook workflow and QA](docs/excel_reporting.md)

## Technical workflow and limitations

PostgreSQL validates eight source tables, reconciles order subtotals and matches effective-dated standard costs at line grain. Python independently verifies counts and financial calculations using Decimal arithmetic. The reporting refresh runs **61 import checks, 20 SQL KPI checks and 19 Python comparisons**. The figure script reads the validated aggregate batch and checks it again before rendering. [Data sources](docs/data_sources.md) · [Database setup](docs/database_setup.md) · [Reporting workflow](docs/reporting_workflow.md)

After setting up the database and Python environment, run from the repository root.

```bash
.venv/bin/python -m pip install -r requirements.txt
bash scripts/refresh_reports.sh
.venv/bin/python -m src.report_figures
```

Use `--batch data/processed/reporting/<batch-id>` to reproduce a specific run. The six figures are original visualizations of aggregates computed from Microsoft AdventureWorks 2014 OLTP through the pinned postgresDBSamples conversion, credited to Lorin Thwaits. The publication scope covers these six PNGs. Generated CSV exports, the raw snapshot, workbook screenshots, and data-filled workbooks stay local. [Source licensing and provenance](docs/data_sources.md)

Historical standard-cost profitability is an estimate. Currency semantics remain unresolved, so the report uses source monetary units and applies no conversion. Order and purchaser counts can overlap across product or territory groups. Historical observations guide proposed tests, with causal impact and realized savings outside the analysis. [KPI definitions](docs/kpi_definitions.md) · [Validation and currency evidence](docs/kpi_validation.md)
