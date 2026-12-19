"""Bronze ingestion layer: raw gzipped CSV -> schema-validated ZSTD Parquet."""

from __future__ import annotations

import logging
import time
from pathlib import Path

import polars as pl

from trade.config import BRONZE_TRADE_DIR, EXPECTED_RAW_COLUMNS, RAW_TRADE_DIR

logger = logging.getLogger(__name__)


def ingest_file(
    source_file: Path, output_dir: Path, *, overwrite: bool = False
) -> tuple[bool, int]:
    """Ingest a single raw .csv.gz file into Bronze Parquet preserving all columns as strings.

    Returns (written, row_count).
    """
    target_name = f"{source_file.name.removesuffix('.csv.gz')}.parquet"
    target_path = output_dir / target_name

    if target_path.exists() and not overwrite:
        return False, 0

    df = pl.read_csv(source_file, infer_schema=False, separator=";")
    if df.columns != EXPECTED_RAW_COLUMNS:
        raise ValueError(
            f"Unexpected schema in {source_file.name}: got {df.columns}, expected {EXPECTED_RAW_COLUMNS}"
        )

    df.write_parquet(target_path, compression="zstd")
    return True, df.height


def run_bronze(
    raw_dir: Path = RAW_TRADE_DIR,
    bronze_dir: Path = BRONZE_TRADE_DIR,
    *,
    overwrite: bool = False,
) -> dict[str, int]:
    """Run Bronze ingestion across all raw .csv.gz files."""
    start = time.perf_counter()
    bronze_dir.mkdir(parents=True, exist_ok=True)

    files = sorted(raw_dir.rglob("*.csv.gz"))
    if not files:
        raise FileNotFoundError(f"No .csv.gz files found in {raw_dir}")

    written_files = 0
    skipped_files = 0
    total_rows = 0

    for source_file in files:
        written, row_count = ingest_file(source_file, bronze_dir, overwrite=overwrite)
        if written:
            written_files += 1
            total_rows += row_count
        else:
            skipped_files += 1

    elapsed = time.perf_counter() - start
    logger.info(
        "Bronze complete in %.2fs: discovered=%d written=%d skipped=%d rows_written=%d",
        elapsed,
        len(files),
        written_files,
        skipped_files,
        total_rows,
    )
    return {
        "discovered": len(files),
        "written": written_files,
        "skipped": skipped_files,
        "rows_written": total_rows,
    }
