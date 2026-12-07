# KPI definitions

## Shared reporting rules

Use calendar periods based on `Sales.SalesOrderHeader.OrderDate`. The proposed eligible population is shipped orders (status 5), which comprises all headers observed on Day 1. Carry order, customer and territory keys from the header and retain unknown dimension buckets. Use order territory for geography. Validate the monetary basis and the meaning of `CurrencyRateID` before publishing cross-territory totals or applying any conversion.

Join headers to detail on `SalesOrderID`. The resulting grain is one row per `(SalesOrderID, SalesOrderDetailID)` before optional dimensions. Reconcile line revenue to `SubTotal` after aggregating lines to order grain. For header-level tax, freight, amounts due or subtotals, sum the header table once per order or use one joined row per order. Verify join cardinality and avoid summing repeated header amounts or deduplicating equal dollar values across different orders.

## Net sales revenue

- **Definition and interpretation** — Merchandise sales after recorded discounts, excluding taxes and freight. Indicates the value of products sold before cost.
- **Formula and grain** — At order-line grain, `UnitPrice × (1 − UnitPriceDiscount) × OrderQty`. Sum eligible lines for the reporting slice.
- **Required fields** — Detail `UnitPrice`, `UnitPriceDiscount`, `OrderQty` and `SalesOrderID`. Header `SalesOrderID`, `OrderDate` and `Status`.
- **Edge cases and validation** — Include zero-value eligible lines. Flag missing prices or discounts and rates outside 0–1. Compare with raw `LineTotal` where useful and reconcile the summed extensions to header `SubTotal` by order with an explicit rounding tolerance. Validate currency and any treatment of returns before claiming net-of-returns revenue.

## Cost of goods sold — standard-cost estimate

- **Definition and interpretation** — Estimated production cost of the merchandise sold based on the historical standard cost effective on the order date.
- **Formula and grain** — At order-line grain, `OrderQty × effective StandardCost`. Sum matched lines and disclose matched line and revenue coverage.
- **Required fields** — Detail `ProductID`, `OrderQty` and `SalesOrderID`. Header `OrderDate`. Cost history `ProductID`, `StartDate`, `EndDate` and `StandardCost`.
- **Edge cases and validation** — Start with inclusive effective dates and null ends as open-ended, subject to boundary validation. Require one match per line. Track uncovered or ambiguous lines, flag unexpected zero or negative costs, and reconcile counts before and after the join. Actual historical COGS is unavailable. Current `Product.StandardCost` is ineligible as a historical substitute.

## Gross profit — standard-cost estimate

- **Definition and interpretation** — Money remaining after estimated merchandise cost on the cost-covered sales population.
- **Formula and grain** — Sum `line net sales − estimated line COGS` for lines with one valid cost match. Report by period and selected dimension.
- **Required fields** — Revenue and estimated COGS inputs above, with the same line identity and eligibility.
- **Edge cases and validation** — Exclude uncovered revenue and disclose coverage. With zero matches, report unavailable. Verify covered net sales minus covered cost equals aggregate estimated profit. Preserve negative values.

## Gross profit margin — standard-cost estimate

- **Definition and interpretation** — Share of covered net sales retained after estimated merchandise cost.
- **Formula and grain** — `Estimated gross profit ÷ net sales on the same cost-covered lines × 100`, calculated after aggregation for each slice.
- **Required fields** — Estimated gross profit and covered net sales inputs.
- **Edge cases and validation** — Report unavailable when covered revenue is zero or no valid cost matches exist. Disclose coverage before comparing margins. Recompute at totals from summed numerators and denominators to preserve sales weighting.

## Distinct order count

- **Definition and interpretation** — Number of eligible sales orders represented in a reporting slice. Indicates purchasing frequency.
- **Formula and grain** — `COUNT(DISTINCT SalesOrderID)`, at reporting-slice grain. Use headers for order-only reporting and qualifying lines to select orders in product slices.
- **Required fields** — Header `SalesOrderID`, `OrderDate` and `Status`. Detail `SalesOrderID` and product keys for product filters.
- **Edge cases and validation** — Empty populations have zero orders. An order can appear in multiple categories. Recompute distinct totals across slices and compare unfiltered header and detail order counts, investigating headers without lines.

## Average order value

- **Definition and interpretation** — Average net merchandise value per eligible order. In a product-filtered view this represents qualifying merchandise value per order containing that selection.
- **Formula and grain** — `Net sales revenue ÷ distinct order count` using the same eligible lines and order population per slice.
- **Required fields** — Net sales and distinct order count inputs.
- **Edge cases and validation** — A zero order denominator yields unavailable. Compare with the mean of qualifying line totals aggregated to order grain and investigate eligible headers without lines.

## Units sold

- **Definition and interpretation** — Merchandise units on eligible order lines. Measures volume and can include mixed product types at higher aggregation levels.
- **Formula and grain** — Sum `OrderQty` once per eligible line.
- **Required fields** — Detail `OrderQty`, `SalesOrderID` and `SalesOrderDetailID`. Header dates and eligibility.
- **Edge cases and validation** — Use zero for an empty eligible population. Investigate missing or nonpositive quantities and any returns outside the extract. Reconcile total quantities before and after joins.

## Year-over-year revenue growth

- **Definition and interpretation** — Percentage change in net sales against a comparable prior-year period.
- **Formula and grain** — `(Current period net sales − prior comparable period net sales) ÷ prior comparable period net sales × 100`, calculated for the same slice and period boundaries one year apart.
- **Required fields** — Net sales inputs and header `OrderDate`.
- **Edge cases and validation** — A missing comparison, zero prior revenue or incomplete unmatched period yields unavailable. Treat 2011 and 2014 as partial. Compare only equivalent covered dates when reporting partial-year growth and label the window. Verify month coverage, identical filters and both underlying totals before calculating growth.
