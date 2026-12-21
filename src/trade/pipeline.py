"""Orchestrator for the end-to-end medallion data pipeline."""

from __future__ import annotations

import argparse
import logging
import shutil
import subprocess
import sys
import time

from trade.bronze import run_bronze
from trade.config import DBT_PROFILES_DIR, DBT_PROJECT_DIR
from trade.quality import run_quality_checks
from trade.reference import run_reference
from trade.silver import run_silver

logger = logging.getLogger(__name__)


def _dbt_executable() -> str:
    found = shutil.which("dbt")
    if found:
        return found
    candidate = DBT_PROJECT_DIR.parents[1] / ".venv" / "bin" / "dbt"
    if candidate.exists():
        return str(candidate)
    raise FileNotFoundError("Could not find 'dbt' executable in PATH or .venv/bin/dbt")


def _run_dbt(subcommand: str) -> None:
    dbt_bin = _dbt_executable()
    cmd = [
        dbt_bin,
        subcommand,
        "--project-dir",
        str(DBT_PROJECT_DIR),
        "--profiles-dir",
        str(DBT_PROFILES_DIR),
    ]
    logger.info("Running: %s", " ".join(cmd))
    subprocess.run(cmd, check=True)


def run_gold() -> None:
    _run_dbt("debug")
    _run_dbt("seed")
    _run_dbt("run")
    _run_dbt("test")


def run_docs() -> None:
    dbt_bin = _dbt_executable()
    cmd = [
        dbt_bin,
        "docs",
        "generate",
        "--project-dir",
        str(DBT_PROJECT_DIR),
        "--profiles-dir",
        str(DBT_PROFILES_DIR),
    ]
    logger.info("Running: %s", " ".join(cmd))
    subprocess.run(cmd, check=True)


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(
        description="End-to-end medallion data pipeline."
    )
    parser.add_argument(
        "--stage",
        choices=["all", "bronze", "silver", "reference", "gold", "quality", "docs"],
        default="all",
        help="Pipeline stage to execute (default: all).",
    )
    parser.add_argument(
        "--overwrite",
        action="store_true",
        help="Overwrite existing Bronze/Silver Parquet outputs instead of skipping.",
    )
    args = parser.parse_args(argv)

    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s | %(levelname)-7s | %(name)s | %(message)s",
        datefmt="%H:%M:%S",
    )

    start = time.perf_counter()
    try:
        if args.stage in ("all", "bronze"):
            run_bronze(overwrite=args.overwrite)
        if args.stage in ("all", "silver"):
            run_silver(overwrite=args.overwrite)
        if args.stage in ("all", "reference"):
            run_reference(overwrite=args.overwrite)
        if args.stage in ("all", "gold"):
            run_gold()
        if args.stage in ("all", "docs"):
            run_docs()
        if args.stage in ("all", "quality"):
            run_quality_checks()
    except Exception:
        logger.exception("Pipeline stage '%s' failed", args.stage)
        sys.exit(1)

    logger.info(
        "Pipeline stage '%s' finished cleanly in %.2fs",
        args.stage,
        time.perf_counter() - start,
    )


if __name__ == "__main__":
    main()
