# Day 2 import validation

Validated on December 7, 2026 against local PostgreSQL 17.12 (Homebrew), database `adventureworks_analytics`, schema `analytics`, with UTF-8 server encoding. The accepted load and an independent TCP validation run each passed all **61 checks** in [the validation script](../sql/03_validate_import.sql).

## Expected and loaded counts

| Table in `analytics` | Expected rows | Loaded rows | Expected and actual columns |
| --- | ---: | ---: | ---: |
| `sales_order_header` | 31,465 | 31,465 | 26 |
| `sales_order_detail` | 121,317 | 121,317 | 11 |
| `customer` | 19,820 | 19,820 | 7 |
| `product` | 504 | 504 | 25 |
| `product_category` | 4 | 4 | 4 |
| `product_subcategory` | 37 | 37 | 5 |
| `sales_territory` | 10 | 10 | 10 |
| `product_cost_history` | 395 | 395 | 5 |

## Integrity and source characteristics

| Check | Expected | Actual |
| --- | --- | --- |
| Column names, order, types and nullability | Match on all eight tables | Match on all eight tables |
| Key definitions | Eight primary keys and eight in-scope foreign keys | All present and validated. There are also 25 check constraints. |
| Duplicate primary key rows or NULL required keys | 0 per table | 0 per table |
| Order lines without an order or product, and orders without a customer | 0 each | 0 each |
| Non-null invalid territory or subcategory references, subcategories without a category, and cost periods without a product | 0 each | 0 each |
| First and last order dates | 2011-05-31 to 2014-06-30 | 2011-05-31 to 2014-06-30 |
| Invalid financial fields, line quantities or historical cost dates | 0 in each of five checks | 0 in each check |
| Products without a subcategory assignment | 209 | 209 |
| Orders with no currency-rate key | 17,489 after raw-file correction | 17,489 |
| Order lines with zero, one or multiple effective cost matches | 64 / 121,253 / 0 | 64 / 121,253 / 0 |

The financial checks cover basic sign and finiteness checks, required source totals, positive quantities, and discounts in the range 0–1. They do not reconcile transaction totals. Optional missing classifications, absent currency-rate keys, and missing cost matches were retained as source characteristics.

## Discrepancy and recovery

The first run surfaced a Day 1 inventory error. The source DDL and an independent raw-file parse confirmed 17,489 blank values at position 19 (`CurrencyRateID`). Positions 17 and 18 (`CreditCardID` and `CreditCardApprovalCode`) each have 1,131 blanks. The failed validation rolled back the schema and all imported rows. The target was verified empty of the project schema before rerunning with the corrected expectation. No source data was edited.

A repeat import against the populated project database was rejected by the empty-table guard. The order-line count remained 121,317.

## Unresolved limits

Full revenue reconciliation, currency interpretation, reporting-period completeness, and profitability KPI implementation remain pending. The historical-cost check evaluates only the dates on observed order lines. It does not establish that every possible calendar date has a unique effective cost. The local schema does not validate references to tables outside the selected subset. See [schema relationships](database_schema.md).
