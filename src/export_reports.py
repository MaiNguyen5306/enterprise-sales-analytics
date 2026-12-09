"""Validate and publish a complete batch of local aggregate CSVs."""

import json
import logging
import shutil
from datetime import datetime, timezone
from pathlib import Path
from tempfile import mkdtemp

import pandas as pd
import psycopg
from psycopg import sql

from src.database import reporting_connection
from src.validate_kpis import validate

LOGGER = logging.getLogger(__name__)
OUTPUT = Path(__file__).resolve().parents[1] / "data" / "processed" / "reporting"
REPORTS = {
    "overall_kpis": ("vw_overall_kpis", ("dimension",)),
    "monthly_performance": ("vw_monthly_performance", ("report_period",)),
    "quarterly_performance": ("vw_quarterly_performance", ("report_period",)),
    "product_performance": ("vw_product_performance", ("dimension_id",)),
    "category_performance": ("vw_category_performance", ("dimension_id",)),
    "territory_performance": ("vw_territory_performance", ("dimension_id",)),
    "customer_segments": ("vw_customer_segments", ("purchase_frequency",)),
    "comparable_period_growth": ("vw_comparable_period_growth", ("period_kind", "sales_year")),
}


def export(connection, destination):
    files = []
    for filename, (view, order_columns) in REPORTS.items():
        query = sql.SQL("SELECT * FROM analytics.{} ORDER BY {}").format(
            sql.Identifier(view), sql.SQL(", ").join(map(sql.Identifier, order_columns))
        )
        with connection.execute(query) as rows:
            # Object dtype keeps Decimal values and optional integer IDs as retrieved.
            columns = [item.name for item in rows.description]
            frame = pd.DataFrame(rows.fetchall(), columns=columns, dtype=object)
        path = destination / f"{filename}.csv"
        frame.to_csv(path, index=False, encoding="utf-8", lineterminator="\n")
        files.append({"filename": path.name, "rows": len(frame)})
    return files


def main():
    logging.basicConfig(level=logging.INFO, format="%(levelname)s %(message)s")
    staging = None
    try:
        with reporting_connection() as connection:
            comparisons = validate(connection)
            OUTPUT.mkdir(parents=True, exist_ok=True)
            staging = Path(mkdtemp(prefix=".staging-", dir=OUTPUT))
            files = export(connection, staging)
        generated_at = datetime.now(timezone.utc)
        manifest = {
            "generated_at_utc": generated_at.isoformat(),
            "validation": {"python": "passed", "comparisons": comparisons},
            "dataset_grain": "aggregate",
            "monetary_basis": "source monetary units; currency compatibility unconfirmed",
            "files": files,
        }
        (staging / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
        batch = OUTPUT / f"{generated_at:%Y%m%dT%H%M%S%fZ}-{staging.name.removeprefix('.staging-')}"
        staging.rename(batch)
        LOGGER.info("Published %d local reports to %s", len(files), batch.relative_to(OUTPUT.parent.parent.parent))
    except (OSError, psycopg.Error, ValueError) as error:
        LOGGER.error("%s", error)
        return 1
    finally:
        if staging is not None and staging.exists():
            shutil.rmtree(staging)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
