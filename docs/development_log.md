# Development log

## Day 1 — Project initialization and business requirements

**Date** — December 6, 2026

**Objective** — Initialize the repository and define a reproducible basis for management reporting on AdventureWorks.

**Completed tasks** — Created the repository scaffold, README, project instructions and documentation. Retrieved eight core CSVs, build metadata, the source README and the PostgreSQL conversion DDL from a pinned commit. Inspected file structure, row counts, date bounds and declared keys.

**Technical learning**

Reviewed the business requirements and foundational sales KPIs, including net sales revenue, estimated cost of goods sold (COGS), estimated gross profit, estimated gross margin, and average order value.

Learned the importance of distinguishing order-level data from order-line data to prevent double-counting order totals when joining relational tables.

Reviewed the initial AdventureWorks data inventory and identified analytical considerations involving incomplete reporting years, order lines without matching historical standard costs, and currency treatment.

Understood why comparable reporting periods and consistent KPI definitions are necessary for reliable business reporting.

**Key decisions** — Use discounted merchandise sales, segment accounts from customer association keys, attribute geography using order territory and estimate profitability from effective-dated standard costs. Track missing cost coverage separately from estimated results.

**Validation** — Parsed the nine CSVs as headerless tab-delimited records and checked consistent widths, date bounds and preliminary cost matching. Checked raw file hashes against the pinned Git tree and the recorded SHA-256 values. Checked documentation links, repository structure, ignore rules and the empty Git index.

**Challenges** — The selected conversion has import-only columns and dependencies outside the retrieved subset. The source has partial years and unmatched historical costs. Currency treatment and the bundled snapshot's redistribution terms still need confirmation.

**Next steps** — During Day 2, choose a PostgreSQL loading approach for the subset, map CSV positions to the target schema and validate row counts, keys and relationships. Review header and line grain and the distinction between standard and actual cost before setting up the database.

## Day 2 — Relational database setup

**Date** — December 7, 2026

**Objective** — Create and validate a reproducible local PostgreSQL database for the eight-table analytical subset.

**Completed tasks** — The project owner installed and configured PostgreSQL 17.12, connected DBeaver to the local database, and completed eight guided SQL exercises. The database setup used the existing installation to create `adventureworks_analytics` and load the eight source tables into `analytics` using client-side COPY. Documented the schema, setup, validation, and practice notes.

**Technical learning**

- Reviewed relational database structure, primary keys, and foreign keys.
- Practiced SELECT, WHERE, ORDER BY, LIMIT, DISTINCT, COUNT, INNER JOIN, and LEFT JOIN through eight guided exercises.
- Practiced calculated columns directly in SQL. Resolved a syntax error by moving the line amount expression into the SELECT list.
- Reviewed how table grain affects row counts and how a left join preserves customers without matching orders.

**Key decisions** — Preserve source column values, keep both composite primary keys, implement in-scope foreign keys, and use transactional schema creation, import and validation. Keep source identifiers for external relationships.

**Validation** — Verified source hashes, field counts and CSV format. The final load and standalone TCP validation each passed 61 checks. A protected repeat import rejected the populated target. At final review, all guided queries ran successfully and all 61 import checks passed again. The exercises returned 121,317 order lines, 31,465 distinct orders, 19,119 purchasing customers, and 701 customers without recorded orders.

**Challenges** — The initial test found 17,489 blank currency-rate keys where Day 1 had reported 1,131. Confirmed the correct field position directly in the raw file, verified rollback, corrected the inventory and reran successfully. The cost match confirmed 64 lines without a historical standard cost.

**Next steps** — Review the final validation and proposed commits. Begin exploratory SQL when Day 3 is assigned.

## Day 3 — Exploratory SQL analysis

**Date** — December 8, 2026

**Objective** — Explore sales volume and preliminary merchandise sales by date, product, territory and customer.

**Completed tasks** — The project owner completed eight guided SQL exercises in DBeaver and saved the queries. Reviewed and ran the saved queries in PostgreSQL. Added read-only exploratory summaries and documented verified results and coverage limits.

**Technical learning** — The project owner practiced aggregation, merchandise sales calculations, GROUP BY, multi-table JOINs, DATE_TRUNC, HAVING, CASE WHEN, CTEs and window functions through guided practice.

**Key decisions** — Use discounted merchandise amounts at line grain, order date for time buckets, and order territory for geography. Keep purchase frequency separate from account type. Kept the category partition in the final ranking query. Removing it was an intentional guided variation for overall ranking.

**Validation** — The guided and exploratory SQL ran in read-only PostgreSQL transactions. All 61 import checks passed again at final review. Product, category, month, quarter, territory and account type reconciled to 274,914 units and the same unrounded preliminary sales total. Frequency segments reconciled to 19,119 purchasing accounts, with 701 accounts without orders.

**Challenges** — Partial calendar years and unresolved currency treatment limit sales comparisons. Omitted aggregated CSV exports because redistribution terms for the bundled snapshot remain unresolved.

**Next steps** — Reconcile line sales to order subtotals and validate KPI definitions when Day 4 is assigned.

## Day 4 — KPI validation and reporting automation

**Date** — December 9, 2026

**Objective** — Validate sales and estimated profitability, document currency evidence, and automate reproducible local reporting.

**Completed tasks** — Reviewed the project owner's eight completed guided SQL exercises. Confirmed the practice view already existed and ran the exercises inside a transaction that rolled back. Added source reconciliation, reporting views, SQL checks, independent Python validation, and a Bash refresh. Generated eight local aggregate datasets and a manifest.

**Technical learning** — Guided practice covered subtotal reconciliation, average order value, historical cost matching and coverage, estimated profitability, comparable-period growth, and view creation. The January–June comparison and practice-only view are deliberate exercise variants.

**Key decisions** — Apply the half-storage-increment subtotal tolerance, use one line per reporting record, preserve missing cost as NULL, and label amounts in source monetary units pending currency confirmation. Use exact period matching and expose additive ratio components.

**Validation** — Rechecked 11 source hashes. All 61 import checks, 20 KPI checks and 19 independent Python comparisons passed. The refresh ran successfully on macOS. The reported territory average order value leader was corrected from Canada to Central based on the SQL results.

**Final refresh audit** — The project owner reported that the original command paused at the PostgreSQL pager and completed a manual run with `PSQL_PAGER=cat`, producing eight local reports. Added `-P pager=off` to every `psql` call in the refresh script. Verified the standard command in a terminal without keyboard input or pager overrides. All 100 checks and comparisons passed again, and the new batch contained eight reports and a manifest.

**Challenges** — 64 lines have no effective standard cost. Currency-rate links and source functions do not establish the monetary denomination of stored sales and costs. Partial periods limit calendar-year comparisons.

**Next steps** — Review the reconciliation and local report batch. Begin Excel management reporting when Day 5 is assigned.

## Day 5 — Excel management reporting and automation

**Date** — December 12, 2026 (Pacific time)

**Objective** — Create a reproducible Excel management workbook from the validated Day 4 aggregate exports.

**Completed tasks** — Codex assisted with the Python workbook generator, source reconciliation and workbook validator. Generated an executive dashboard, five management reports and eight supporting data sheets. Added a territory dropdown, formula-based reconciliation and Pending manual reviewer fields. Documented generation and manual QA.

**Key decisions** — Retain source monetary units and covered-sales estimates. Normalize export percent points to Excel fractions. Keep the workbook local, and keep Excel generation separate from the CSV-only refresh.

**Validation** — Confirmed local main matched GitHub and reran all 100 reporting checks. Workbook generation and validation passed on macOS, with 3,445 source comparisons, 14 sheets, 17 tables, 742 formulas, 15 charts and 39 Pending reviewer rows. An incomplete batch left existing output untouched, and the validator rejected a broken formula reference.

**Manual financial review** — The project owner confirmed that the executive dashboard, financial KPIs, all 39 reconciliation checks, and visual presentation were satisfactory in Excel. Recorded Pass for the 39 reviewer statuses in the existing local workbook. The automation still initializes new workbooks with Pending reviewer statuses.

**Final audit** — Reran all 100 upstream checks and 3,445 workbook source comparisons. Microsoft Excel recalculated a temporary copy and returned PASS for all 39 automated checks. Programmatically setting the territory cell returned the expected metrics for Central and Canada. Confirmed the reviewed original was unchanged and a fresh generation still initialized all 39 reviewer rows to Pending.

**Challenges** — The saved workbook had no populated formula caches at the time of the status edit. The edit preserved the existing formulas and cache state. Manual dropdown interaction and other unreported functional checks remain unconfirmed. Currency compatibility and source redistribution remain unresolved.

**Next steps** — Complete the remaining functional QA before publication decisions.

## Sales report publication preparation

**Date** — December 30, 2026 (Pacific time)

Reframed the README around verified sales findings and proposed management actions. Added six reproducible aggregate charts and documented the scope for their publication. PostgreSQL confirmed the 99.09% June 2014 sales decline and orders on all 30 days. The cause remains unverified.

The reporting refresh passed 100 upstream checks, and chart generation passed 3,445 source comparisons. A repeat render reproduced the PNG hashes. Raw data, generated CSVs, workbook screenshots, and data-filled workbooks remain local.
