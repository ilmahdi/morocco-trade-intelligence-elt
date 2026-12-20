"""DuckDB data quality profiling and end-to-end Bronze -> Silver -> Gold reconciliation."""

from __future__ import annotations

import logging
import time
from pathlib import Path
from typing import Any

import duckdb

from trade.config import (
    BRONZE_TRADE_DIR,
    SILVER_TRADE_DIR,
    TEXT_REPAIR_COLUMNS,
    WAREHOUSE_PATH,
)

logger = logging.getLogger(__name__)


def run_quality_checks(
    bronze_dir: Path = BRONZE_TRADE_DIR,
    silver_dir: Path = SILVER_TRADE_DIR,
    warehouse_path: Path = WAREHOUSE_PATH,
    rel_tol: float = 1e-9,
) -> dict[str, Any]:
    """Verify Bronze, Silver, and Gold parity and surface remaining anomalies."""
    start = time.perf_counter()
    con = duckdb.connect(str(warehouse_path), read_only=True)
    try:
        bronze_glob = str(bronze_dir / "*.parquet")
        silver_glob = str(silver_dir / "**" / "*.parquet")

        bronze_rows = con.execute(
            f"SELECT COUNT(*) FROM read_parquet('{bronze_glob}')"
        ).fetchone()[0]

        silver_rows, silver_weight, silver_value, silver_supp = con.execute(
            f"""
            SELECT
                COUNT(*),
                SUM(weight_kg),
                SUM(trade_value_mad),
                SUM(supplementary_unit)
            FROM read_parquet('{silver_glob}', hive_partitioning = false, union_by_name = true)
            """
        ).fetchone()

        gold_rows, gold_weight, gold_value, gold_supp = con.execute(
            """
            SELECT
                COUNT(*),
                SUM(weight_kg),
                SUM(trade_value_mad),
                SUM(supplementary_unit)
            FROM fact_trade
            """
        ).fetchone()

        dup_grain = con.execute(
            """
            SELECT COUNT(*) FROM (
                SELECT trade_date, hs_product_code, country_code, flow_code
                FROM fact_trade
                GROUP BY 1, 2, 3, 4
                HAVING COUNT(*) > 1
            )
            """
        ).fetchone()[0]

        corrupted_checks = " + ".join(
            f"SUM(CASE WHEN contains({col}, '¿') THEN 1 ELSE 0 END)"
            for col in TEXT_REPAIR_COLUMNS
        )
        corrupted_chars = con.execute(
            f"""
            SELECT {corrupted_checks}
            FROM read_parquet('{silver_glob}', hive_partitioning = false, union_by_name = true)
            """
        ).fetchone()[0]

    finally:
        con.close()

    def rel_diff(a: float, b: float) -> float:
        return abs(a - b) / max(abs(b), 1.0)

    checks = {
        "bronze_silver_row_match": bronze_rows == silver_rows,
        "silver_gold_row_match": silver_rows == gold_rows,
        "weight_reconciled": rel_diff(gold_weight, silver_weight) <= rel_tol,
        "value_reconciled": rel_diff(gold_value, silver_value) <= rel_tol,
        "supp_unit_reconciled": rel_diff(gold_supp, silver_supp) <= rel_tol,
        "fact_grain_unique": dup_grain == 0,
    }

    report: dict[str, Any] = {
        "bronze_rows": bronze_rows,
        "silver_rows": silver_rows,
        "gold_rows": gold_rows,
        "silver_weight_kg": silver_weight,
        "gold_weight_kg": gold_weight,
        "silver_value_mad": silver_value,
        "gold_value_mad": gold_value,
        "silver_supp_unit": silver_supp,
        "gold_supp_unit": gold_supp,
        "duplicate_grain_groups": dup_grain,
        "remaining_inverted_question_marks": corrupted_chars,
        "checks": checks,
        "all_passed": all(checks.values()),
        "elapsed_seconds": round(time.perf_counter() - start, 2),
    }

    for name, passed in checks.items():
        status = "PASS" if passed else "FAIL"
        logger.info("Quality check [%s]: %s", status, name)

    logger.info(
        "Rows: bronze=%d silver=%d gold=%d | remaining '¿'=%d | elapsed=%.2fs",
        bronze_rows,
        silver_rows,
        gold_rows,
        corrupted_chars,
        report["elapsed_seconds"],
    )

    if not report["all_passed"]:
        failed = [k for k, v in checks.items() if not v]
        raise RuntimeError(f"Reconciliation checks failed: {failed}")

    return report
