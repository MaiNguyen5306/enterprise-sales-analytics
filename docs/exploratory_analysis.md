# Day 3 exploratory SQL analysis

Verified on December 8, 2026 in PostgreSQL using the `analytics` schema in `adventureworks_analytics`. The [guided exercises](../sql/practice/day03.sql) and [exploratory summaries](../sql/04_exploratory_analysis.sql) can be rerun with `psql -X -v ON_ERROR_STOP=1 -d adventureworks_analytics -f <sql-file>` from the repository root.

Preliminary net merchandise sales sum `order_qty × unit_price × (1 − unit_price_discount)` at order-line grain, excluding tax and freight. Amounts are in source monetary units. Currency interpretation, reconciliation to order subtotals, and profitability remain for later milestones. Reconcile before rounding. Summing group values displayed to two decimals differed from the rounded overall amount by up to 0.02 in the tested breakdowns.

## Guided practice verification

| Exercise | PostgreSQL result |
| --- | --- |
| 1. Sales volume | 121,317 lines, 31,465 distinct orders, 274,914 units |
| 2. Preliminary merchandise sales | 110,373,889.3134 before discounts, 527,507.913512 in discounts, 109,846,381.399888 after discounts |
| 3. Products by units | 10 rows. AWC Logo Cap led with 8,311 units. |
| 4. Territory sales | 10 rows. Southwest had the most preliminary net sales, and Australia had the most distinct orders. |
| 5. Monthly sales | 38 observed months from May 2011 through June 2014. March 2014 had the largest monthly preliminary amount at 7,217,531.09. |
| 6. Customers with at least five orders | 407 purchasing customers |
| 7. Purchase frequency | 19,119 purchasing customers across the three segments below |
| 8. Category product ranks | 266 sold products across four categories. Rank 1 products by units were Water Bottle - 30 oz. (Accessories), Mountain-200 Black, 38 (Bikes), AWC Logo Cap (Clothing), and LL Road Frame - Black, 52 (Components). |

Exercise 8 uses `DENSE_RANK()` with `PARTITION BY category_name` so rank starts at 1 in each category and tied products share a rank. The project owner intentionally removed the partition in a guided variation to practice overall ranking. The saved category-level query includes the partition. Exercise 7 starts at order-header grain and therefore covers purchasing customers. The counts below sum to 31,465 orders.

| Frequency segment | Orders per customer | Customers | Orders |
| --- | ---: | ---: | ---: |
| One-time | 1 | 11,649 | 11,649 |
| Repeat | 2–4 | 7,063 | 16,102 |
| Frequent | 5 or more | 407 | 3,714 |

## Observed findings

| Year | Observed months | Orders | Units | Preliminary net sales |
| --- | ---: | ---: | ---: | ---: |
| 2011, from May 31 | 8 | 1,607 | 12,888 | 12,641,672.21 |
| 2012 | 12 | 3,915 | 68,579 | 33,524,301.32 |
| 2013 | 12 | 14,182 | 131,788 | 43,622,479.05 |
| 2014, through June 30 | 6 | 11,761 | 61,659 | 20,057,928.81 |

- **Time** — The two years with all 12 months represented, 2012 and 2013, show higher orders, units and preliminary net sales in 2013. The 2011 and 2014 totals cover partial years.
- **Product** — Bikes led category preliminary net sales at 94,651,172.70. Mountain-200 Black, 38 led products by preliminary net sales at 4,400,592.80 on 2,977 units. AWC Logo Cap led by units, so volume and preliminary sales value produced different rankings.
- **Territory** — Southwest led preliminary net sales at 24,184,609.60. Australia led order count at 6,843. The ordering depends on the measure. The snapshot provides no external demand or growth targets.
- **Account type** — The 635 purchasing store-associated accounts placed 3,806 orders and recorded 80,487,704.18 in preliminary net sales. The 18,484 purchasing person-only accounts placed 27,659 orders and recorded 29,358,677.22. The 701 accounts without orders were all store-associated. Account type uses customer association keys. Purchase frequency uses a separate count of orders.

All 61 import checks passed again. The exploratory queries retain unknown geography and classification groups through left joins. The results returned ten named territories and four named categories. Historical standard-cost coverage and currency handling remain as documented in the [import validation](import_validation.md). Profit and margin, final KPI calculations, and management recommendations remain pending.

## Final reconciliation

PostgreSQL grouped all 121,317 order lines separately by product, category, month, quarter, territory, and account type. Each breakdown summed to **274,914 units** and exactly **109,846,381.399888** in preliminary net merchandise sales before display rounding. The checks covered 266 sold products, four categories, 38 months, 13 quarters, ten territories, and two account types. The reconciliation included all sold products, beyond the ranked top ten. There were zero order lines with an unknown category or territory. The first observed quarter, Q2 2011, begins with orders on May 31.

The purchase-frequency segments total 19,119 purchasing accounts. Adding 701 accounts without orders reconciles to the 19,820-account customer table. The two account types independently reconcile to all 19,820 accounts, and both segment approaches account for 31,465 orders.

## Hypotheses and publication scope

Differences in product mix and order size could explain the different territory rankings by orders and preliminary sales. That explanation remains a hypothesis. The observed rankings alone provide no evidence of future growth or profitability.

Aggregated exploratory CSVs were omitted because redistribution terms for the bundled snapshot remain unresolved. The repository contains SQL and aggregate findings in Markdown. The raw source files and row-level outputs were excluded from publication. See the [source licensing notes](data_sources.md).
