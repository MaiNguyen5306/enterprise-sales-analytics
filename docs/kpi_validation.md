# KPI validation

Validation ran on December 9, 2026 in PostgreSQL 17.12 against the pinned AdventureWorks 2014 OLTP snapshot. All 31,465 source orders are shipped (status 5). Monetary figures use source monetary units. Profitability estimates depend on compatible sale and cost currency.

## Verified overall metrics

| Metric | Result |
| --- | ---: |
| Order lines | 121,317 |
| Orders | 31,465 |
| Units | 274,914 |
| Purchasing accounts | 19,119 |
| Accounts with no recorded order | 701 |
| Gross merchandise sales | 110,373,889.3134 |
| Line discounts | 527,507.913512 |
| Net merchandise sales | 109,846,381.399888 |
| Average order value | 3,491.07 |
| Average units per order | 8.74 |
| Cost-covered sales | 109,809,274.177888 |
| Estimated standard COGS | 97,257,907.9547 |
| Estimated gross profit | 12,551,366.223188 |
| Estimated gross margin | 11.4302% |
| Historical cost coverage by line | 99.9472% |
| Historical cost coverage by sales | 99.9662% |
| Overall sales contribution | 100% |

## Order subtotal reconciliation

The [reconciliation query](../sql/05_kpi_calculations.sql) aggregates detail by order before a full join to order headers. The signed difference is source subtotal minus calculated net merchandise sales. Both grand totals round to 109,846,381.40, with the following independent order-level evidence.

| Check | Value |
| --- | ---: |
| Source subtotal total | 109,846,381.4039 |
| Calculated subtotal total | 109,846,381.399888 |
| Signed and absolute grand-total difference | +0.004012 and 0.004012 |
| Sum of absolute order discrepancies | 0.017770 |
| Maximum absolute order discrepancy | 0.000050 |
| Positive differences | 399 orders, +0.010891 |
| Negative differences | 296 orders, −0.006879 |
| Orders above 0.00005, 0.0001 or 0.005 | 0 at each threshold |
| Orders without detail or detail lines without headers | 0 each |

Positive and negative discrepancies partially cancel. The hard threshold is **0.00005 per order**, half of one 0.0001 storage increment in the upstream four-decimal subtotal. The greatest observed difference equals that threshold. The other thresholds provide a storage-unit and half-cent comparison. Arithmetic is exact PostgreSQL `numeric` until division or display formatting.

## Currency evidence and decision

- The pinned conversion describes the detail price as the selling price and the header subtotal as a sum of line amounts. It stores a nullable rate key. Microsoft's OLTP definition computes `LineTotal` from quantity, unit price and discount. Its sales detail trigger writes the sum to `SubTotal` without using the rate, and the shipped-order trigger sums subtotals for territory totals without a conversion. The installer is a related official release and does not establish the earlier snapshot's pricing pipeline. [Pinned conversion DDL](https://github.com/morenoh149/postgresDBSamples/blob/2bdc9539762092912655e1b82b7433d3151389dc/adventureworks/install.sql) · [Microsoft OLTP installer](https://github.com/microsoft/sql-server-samples/blob/master/samples/databases/adventure-works/oltp-install-script/instawdb.sql)
- A local inspection of the pinned rate file found 13,532 rates, all with `FromCurrencyCode = USD`. All 13,976 populated order rate IDs resolved and all rate dates matched their order date. The destination codes for linked orders were AUD (6,675), CAD (3,839), GBP (3,155), EUR (172), DEM (76) and FRF (59). The key identifies a dated exchange-rate record, including its source and destination codes, average rate and end-of-day rate. It does not establish the denomination of the recorded order amounts. [Pinned rate file](https://github.com/morenoh149/postgresDBSamples/blob/2bdc9539762092912655e1b82b7433d3151389dc/adventureworks/data/CurrencyRate.csv)
- Of 17,489 blank rate keys, 12,020 occur in US territories and 5,469 outside them. An absent key indicates no linked rate in the extract. A domestic order or optional conversion workflow could explain some missing keys, but the generation rule is undocumented. There are 614 identical product, price and discount combinations between CAD-linked orders and US-territory orders without a rate. This and the subtotal logic favor a common stored price basis, but leave the exact currency and order-entry behavior unresolved.
- Microsoft's `ufnGetProductStandardCost` returns the effective cost from history using inclusive bounds and an open-ended fallback, without exchange conversion. Its `uspGetBillOfMaterials` retrieves catalog standard cost alongside list price but provides no currency metadata. Historical cost is modeled by product and date, and the compatibility of its currency with the recorded sales price remains unverified. [Microsoft OLTP installer](https://github.com/microsoft/sql-server-samples/blob/master/samples/databases/adventure-works/oltp-install-script/instawdb.sql)

The workflow applies no exchange-rate conversion. Validated amounts describe calculations in source monetary units. Consolidated USD, local transaction amounts, and actual accounting profit require additional evidence. To reproduce the profiling, download the pinned rate file to a temporary location. Its SHA-256 is `218a8893b77c99c6f2b2941932e83c822423178beabc3f9e22f0ecdcf5868620`. Parse it as headerless tab-delimited CSV. Match rate position 1 to header position 19, compare rate date at position 2 with header order date at position 3, and group linked rows by destination at rate position 4. The workflow keeps the eight-table database and excludes the rate file from exports.

## Historical cost coverage

The reporting line view counts valid candidates using product ID and inclusive timestamps. A NULL end date is open-ended. A single candidate supplies standard cost. Zero or multiple matches leave cost, covered sales and profit NULL. The lateral aggregate preserves line grain even if cost history later overlaps.

- Exactly one match for 121,253 lines, no match for 64, multiple matches for zero.
- No overlapping intervals in the 395 stored cost rows. There are 195 open intervals and 85,696 matched lines using them. There are 4,309 matches exactly at the start and 16 exactly at the end.
- Uncovered net sales total **37,107.2220**. All 64 lines are in Germany and span May 2013 to April 2014. June 2013 has the largest uncovered amount, 7,956.4956. Road-650 Red, 60 leads by product at 6,201.2808.
- Uncovered sales by category are Bikes 30,646.5120, Components 3,516.6280, Clothing 2,929.0820 and Accessories 15. The [KPI validator](../sql/07_validate_kpis.sql) prints the complete product, category, territory and month breakdown.
- Bikes had the highest estimated gross profit at 10,515,096.59. Accessories had the highest estimated gross margin at 49.88%. The margin uses covered sales as its denominator.
- **Central** had the highest territory average order value, at 20,542.88 from 385 orders. Canada averaged 4,021.58. These are source-unit comparisons with different order populations.

## Comparable periods

The calendar emits explicit rows for absent months within the extract. A period is marked complete when it lies within observed extract bounds, contains all expected months, and each expected month has sales activity. This is a coverage indicator. It does not certify that every date or transaction is present.

| Window | Prior net sales | Current net sales | Growth |
| --- | ---: | ---: | ---: |
| 2013 calendar year vs 2012 | 33,524,301.32 | 43,622,479.05 | 30.12% |
| Jan–Jun 2013 vs Jan–Jun 2012 | 17,230,360.40 | 18,675,822.38 | 8.39% |
| Jan–Jun 2014 vs Jan–Jun 2013 | 18,675,822.38 | 20,057,928.81 | 7.40% |

There are 38 months and 13 quarters. May 2011 and Q2 2011 are partial. Calendar years 2011 and 2014 are partial, while Jan–Jun 2014 qualifies. The growth view matches the same window exactly one year earlier. Missing or incomplete periods and zero prior sales yield NULL growth. Empty calendar periods retain their date and completeness flag with NULL metrics.

## Validation results

All 61 import checks, 20 SQL KPI checks, and 19 independent Python comparisons passed. The SQL checks cover source grain, additive totals, coverage, weighted ratios, segment counts, zero-order denominators and period comparability. Python reads raw headers, lines and historical costs using separate queries, performs date matching and arithmetic with `Decimal`, and compares 14 exact components and five ratios with a maximum absolute error of 0.000000000001. Any failed check stops the refresh. The 64 uncovered costs and partial periods are documented source limitations. [Reporting workflow](reporting_workflow.md)
