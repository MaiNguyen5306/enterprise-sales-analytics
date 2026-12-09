"""Read reporting data through a consistent, read-only PostgreSQL snapshot."""

import os
from contextlib import contextmanager

import psycopg
from psycopg.rows import dict_row


@contextmanager
def reporting_connection():
    # libpq supplies PGHOST, PGPORT, PGUSER, PGPASSFILE and other normal defaults.
    database = os.environ.get("PGDATABASE") or "adventureworks_analytics"
    with psycopg.connect(dbname=database, row_factory=dict_row, connect_timeout=5) as connection:
        connection.execute("SET TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY")
        yield connection
