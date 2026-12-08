# Enterprise Sales & Performance Analytics

A portfolio case study that simulates an internal analytics assignment for Adventure Works Cycles, a fictional multinational manufacturing and retail company. The project uses historical sample transactions to support management decisions about sales trends, profitability, product mix, customer purchasing and territory growth.

**Current status — Day 2 complete.** The local PostgreSQL database contains all eight source tables and passed all 61 import validation checks. The project owner connected through DBeaver and completed eight guided SQL exercises.

## Technology stack

- PostgreSQL for relational modeling and SQL analysis
- Microsoft Excel for management reporting
- Tableau for interactive business intelligence
- Python only when lightweight data preparation is needed
- Git and GitHub for version control and Markdown for documentation

## Data and workflow

The project uses a pinned community PostgreSQL conversion of the AdventureWorks 2014 OLTP sample. Microsoft publishes the official AdventureWorks materials. See [data sources and retrieval](docs/data_sources.md) for attribution, reproducibility and licensing.

The source is loaded into PostgreSQL, with table grains, keys and import checks documented in the [local setup guide](docs/database_setup.md), [schema reference](docs/database_schema.md), and [import results](docs/import_validation.md). The planned workflow continues with SQL exploration, KPI reconciliation, an Excel management report, a Tableau dashboard and a written management brief. The [business requirements](docs/business_requirements.md) capture the five questions driving those deliverables.

## Repository structure

| Path | Purpose |
| --- | --- |
| `data/raw/` | Local source files preserved byte-for-byte and excluded from Git |
| `data/processed/` | Prepared data for reporting |
| `sql/` | Schema, atomic import and validation |
| `sql/practice/` | Guided SQL exercises and queries |
| `database/` | Reserved for supporting database assets |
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
