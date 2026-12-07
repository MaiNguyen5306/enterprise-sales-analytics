# Enterprise Sales & Performance Analytics

A portfolio case study that simulates an internal analytics assignment for Adventure Works Cycles, a fictional multinational manufacturing and retail company. The project uses historical sample transactions to support management decisions about sales trends, profitability, product mix, customer purchasing and territory growth.

**Current status — Day 1: Project initialization.** The repository scaffold, source inventory and analytical requirements are in place.

## Technology stack

- PostgreSQL for relational modeling and SQL analysis
- Microsoft Excel for management reporting
- Tableau for interactive business intelligence
- Python only when lightweight data preparation is needed
- Git and GitHub for version control and Markdown for documentation

## Data and workflow

The project uses a pinned community PostgreSQL conversion of the AdventureWorks 2014 OLTP sample. Microsoft publishes the official AdventureWorks materials. See [data sources and retrieval](docs/data_sources.md) for attribution, reproducibility and licensing.

The planned workflow is to load the source into PostgreSQL, validate table grains and joins, explore the transactions, reconcile KPI calculations, and deliver an Excel management report, a Tableau dashboard and a written management brief. The [business requirements](docs/business_requirements.md) capture the five questions driving those deliverables.

## Repository structure

| Path | Purpose |
| --- | --- |
| `data/raw/` | Local source files preserved byte-for-byte and excluded from Git |
| `data/processed/` | Prepared data for reporting |
| `sql/practice/` | SQL learning exercises |
| `database/` | PostgreSQL setup and schema assets |
| `excel/`, `dashboard/` | Excel and Tableau deliverables |
| `reports/` | Business insights and recommendations |
| `scripts/`, `tests/` | Lightweight support scripts and validation |
| `docs/` | Requirements, provenance, dictionary, inventory, KPI definitions and development log |
| `AGENTS.md`, `.gitignore` | Project working instructions and Git exclusions |

## Eight-day development roadmap

| Day | Milestone |
| --- | --- |
| 1 | Project initialization and business requirements |
| 2 | Relational database setup |
| 3 | Exploratory SQL analysis |
| 4 | KPI calculations and validation |
| 5 | Excel management reporting |
| 6 | Tableau dashboard |
| 7 | Business insights and recommendations |
| 8 | Final audit and portfolio publication |
