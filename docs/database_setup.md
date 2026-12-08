# Local database setup

## Prerequisites

- A running local PostgreSQL instance with `psql`, `createdb` and `pg_isready` on your PATH. The reference run used PostgreSQL 17.12 from Homebrew.
- A local role with permission to create a database and own its project schema. Use your existing local authentication.
- The pinned AdventureWorks CSVs under `data/raw/adventureworks/data/`. Follow the [source retrieval and hash verification instructions](data_sources.md).
- DBeaver is optional for browsing and practice. Run the import in `psql` because it uses client-side `\copy`.

Check the client, server and target database from your terminal.

```sh
psql --version
pg_isready -h localhost -p 5432
psql -X -d postgres -c "SELECT current_user, current_setting('server_version'), current_setting('port');"
psql -X -d postgres -c "SELECT datname FROM pg_database WHERE datname = 'adventureworks_analytics';"
```

The terminal examples use the default Unix socket and current local role. If your server uses different settings, pass `-h`, `-p`, or `-U` consistently to the PostgreSQL commands as needed. Keep authentication details outside the repository.

## Create, load and validate

Run from the repository root. If the database exists, inspect it first. For the existing loaded project database, skip to the validation-only command. For a fresh target, create it once.

```sh
createdb -T template0 -E UTF8 adventureworks_analytics
```

Then create the schema, load the eight tables, and validate the result in one transaction.

```sh
psql -X --single-transaction -d adventureworks_analytics \
  -f sql/01_create_schema.sql \
  -f sql/02_import_data.sql \
  -f sql/03_validate_import.sql
```

Schema creation creates `analytics` and its eight tables. The import takes write locks in dependency order and requires empty tables. Any schema, CSV, constraint or validation error aborts the transaction. The database itself may remain empty because it was created separately. After correcting an error, inspect the target and rerun the same command if the project schema is absent. To reproduce the build alongside the populated database, create a separate disposable database using a different name and pass that name to `psql`. If you deliberately provisioned this schema and left all tables empty, run only the import and validation files together with `--single-transaction`.

Run validation on the existing snapshot without reloading.

```sh
psql -X --single-transaction -d adventureworks_analytics -f sql/03_validate_import.sql
```

## File format and load order

The eight inputs were verified against their pinned hashes. They contain UTF-8, CRLF line endings and headerless tab-separated records. The files contain no BOM, embedded line breaks, quote bytes, backslashes, NUL bytes or literal `NULL` or `\N` markers. PostgreSQL CSV mode interprets an unquoted empty field as NULL and uses standard double-quote escaping. Backslash has no CSV escape role. `\copy` lists columns explicitly in raw order and fails on malformed records. The loader uses the original files directly.

Load order and exact table names are `analytics.sales_territory`, `analytics.customer`, `analytics.product_category`, `analytics.product_subcategory`, `analytics.product`, `analytics.product_cost_history`, `analytics.sales_order_header`, and `analytics.sales_order_detail`. See the [schema reference](database_schema.md) and [validation results](import_validation.md).

## DBeaver connection

1. Create a new PostgreSQL connection in DBeaver.
2. Enter host `localhost`, port `5432`, database `adventureworks_analytics`, and your local PostgreSQL role. Use the authentication already configured for your server.
3. Test the connection. Open the `analytics` schema under **Schemas** and expand **Tables**. Refresh the navigator if it was open during the import.
4. Open a SQL editor on that connection and open `sql/practice/day02.sql` to work through the exercises.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| `psql` unavailable | Check that your PostgreSQL installation's `bin` directory is on PATH. |
| Connection refused or role error | Check host, port, running service and local role. If the socket and TCP use different authentication, test the same endpoint that DBeaver will use. |
| CSV file missing | Run from the repository root and check pinned files and exact case-sensitive names. |
| Invalid input syntax, encoding error or wrong field count | Read the failing table and line from `psql`. Verify the source hash, headerless format and tab delimiter. Retrieve the original file again if it differs from the pinned hash. |
| Schema already exists or tables are populated | Inspect the target. Use validation-only mode for a loaded snapshot or a separate database for a fresh run. |
| Validation failure | Read the FAIL rows and compare with the pinned source and mapping. The combined command rolls back on failure. |
