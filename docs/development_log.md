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
