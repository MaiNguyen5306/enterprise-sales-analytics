# Business requirements

## Context and stakeholders

Adventure Works Cycles is a fictional multinational manufacturer and retailer. In this portfolio simulation, management needs a consistent view of historical sales and estimated profitability before deciding where to focus product, customer and territory growth efforts. The case study uses sample data.

| Stakeholder | Decision or reporting need |
| --- | --- |
| Executive leadership | Track performance trends and prioritize growth opportunities |
| Finance | Reconcile revenue and understand standard-cost estimates and coverage |
| Sales and territory managers | Compare order activity and customer purchasing across territories |
| Product managers | Evaluate revenue, sales volume and margins across products and categories |

## Objectives and business questions

Build reproducible measures for historical sales, profitability, customer purchasing, product performance and geography. Use them to answer the project owner's questions.

1. How have revenue, gross profit, and sales volume changed across the available historical years?
2. Which products, categories, and regions have the strongest and weakest profit margins?
3. Which customer segments contribute the most revenue, and what are their purchasing patterns?
4. Which products generate the most revenue, and does high sales volume translate into higher profitability?
5. How does sales performance vary across territories, and which regions present growth opportunities?

## Scope

Analyze historical merchandise transactions by order date, product and category, customer segment and order territory. Compare customer purchasing through order frequency, order value and units. Use first and last observed sales dates to flag partial years. Treat regional growth opportunities as hypotheses supported by descriptive evidence.

Forecasting, customer contact data, external market sizing, causal claims and actual ledger profitability are outside scope. Day 1 covers the workspace, source inspection and specification.

## Expected deliverables and success criteria

| Deliverable | Success criteria |
| --- | --- |
| PostgreSQL model and SQL analysis | Source can be retrieved from the pinned commit. Keys, joins and row grains are checked. |
| KPI specifications and validation | Revenue reconciles to order subtotals within a documented precision rule. Profit measures disclose eligible revenue and cost coverage. |
| Excel management report and Tableau dashboard | Totals tie back to the same SQL definitions, filters and comparison periods. Users can compare products, segments and territories. |
| Management brief | Addresses all five questions with reproducible evidence, limitations and actionable next steps. |

## Assumptions and limitations

- Segment by customer keys. A populated StoreID indicates a store-associated customer, including records that also have PersonID. PersonID alone identifies a person-only customer. Retain an unknown segment and verify the mapping before reporting. OnlineOrderFlag is a separate order channel.
- Use order territory for geographic sales and retain an unknown bucket. Customer territory describes the account and can differ from order territory.
- Historical standard costs support estimates where an effective-dated match exists. Actual transaction-level COGS is unavailable in the selected files.
- Currency comparability, order-status eligibility and the completeness of the middle years require validation before reporting. See [KPI definitions](kpi_definitions.md).
