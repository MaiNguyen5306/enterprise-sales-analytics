# KPI definitions

## Shared reporting rules

Use calendar periods based on `Sales.SalesOrderHeader.OrderDate`. Reporting includes shipped orders (status 5), which comprise all orders in the pinned snapshot. Carry order, customer and territory keys from the header and retain unknown dimension buckets. Use order territory for geography. Use source monetary units. Currency conversion and confirmed consolidated USD amounts remain out of scope pending stronger evidence. See [currency and reconciliation evidence](kpi_validation.md).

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
- **Edge cases and validation** — Match effective dates inclusively and treat NULL ends as open-ended. Require one match per line. Track uncovered or ambiguous lines, flag unexpected zero or negative costs, and reconcile counts before and after the join. Actual historical COGS is unavailable. Current `Product.StandardCost` is ineligible as a historical substitute.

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
- **Edge cases and validation** — An absent calendar period displays blank metrics and an incomplete flag. Investigate missing or nonpositive quantities and any returns outside the extract. Reconcile total quantities before and after joins.

## Year-over-year revenue growth

- **Definition and interpretation** — Percentage change in net sales against a comparable prior-year period.
- **Formula and grain** — `(Current period net sales − prior comparable period net sales) ÷ prior comparable period net sales × 100`, calculated for the same slice and period boundaries one year apart.
- **Required fields** — Net sales inputs and header `OrderDate`.
- **Edge cases and validation** — A missing comparison, zero prior revenue or incomplete unmatched period yields unavailable. Treat 2011 and 2014 as partial. Compare only equivalent covered dates when reporting partial-year growth and label the window. Verify month coverage, identical filters and both underlying totals before calculating growth.

## Additional reporting metrics

| Metric | Formula and reporting grain |
| --- | --- |
| Gross merchandise sales | Sum `order_qty × unit_price` over eligible lines. |
| Line discounts | Sum `order_qty × unit_price × unit_price_discount` over eligible lines. Subtract this from gross merchandise sales to obtain net merchandise sales. |
| Purchasing accounts | Count distinct `customer_id` on eligible lines in the reporting slice. The frequency view starts with every customer and includes a no-order segment. |
| Average units per order | Units divided by distinct orders in the same slice, or NULL with zero orders. |
| Cost-covered net sales | Sum net sales on lines with exactly one historical cost match. Unmatched and ambiguous lines remain outside estimated profitability. |
| Cost coverage by lines and sales | Divide uniquely matched lines by all eligible lines, or covered net sales by total net sales. Multiply each ratio by 100. A zero denominator yields NULL. |
| Sales contribution | Net merchandise sales in a slice divided by overall net merchandise sales, multiplied by 100. A zero denominator yields NULL. |

The reporting layer stores unrounded numeric components. Recalculate ratios from components at the intended grain and format only for presentation. Distinct orders and customers may appear in multiple buckets. See the [view and export grains](reporting_workflow.md).
