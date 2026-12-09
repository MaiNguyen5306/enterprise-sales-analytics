#!/usr/bin/env bash
set -euo pipefail

trap 'printf "Reporting refresh failed. Inspect the error above.\n" >&2' ERR
repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_dir"

python="${REPORTING_PYTHON:-$repo_dir/.venv/bin/python}"
export PGDATABASE="${PGDATABASE:-adventureworks_analytics}"
export PGCONNECT_TIMEOUT="${PGCONNECT_TIMEOUT:-5}"

if ! command -v psql >/dev/null 2>&1; then
    printf 'psql is required on PATH.\n' >&2
    exit 1
fi
if ! "$python" -c 'import pandas, psycopg'; then
    printf 'Set up the virtual environment from requirements.txt or set REPORTING_PYTHON.\n' >&2
    exit 1
fi

psql -X -w -P pager=off -v ON_ERROR_STOP=1 -qAt -c 'SELECT 1' >/dev/null
psql -X -w -P pager=off --single-transaction -f sql/03_validate_import.sql
psql -X -w -P pager=off --single-transaction -f sql/07_validate_kpis.sql
"$python" -m src.export_reports
printf 'Reporting refresh complete. SQL and Python validation passed.\n'
