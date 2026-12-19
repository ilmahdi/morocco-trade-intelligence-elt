"""Silver transformation layer: clean, type, normalize, repair encoding, and partition."""

from __future__ import annotations

import logging
import shutil
import time
from pathlib import Path

import polars as pl

from trade.config import (
    BRONZE_TRADE_DIR,
    NUMERIC_COLUMNS,
    RENAME_MAP,
    SILVER_REQUIRED_NON_NULL,
    SILVER_TRADE_DIR,
    TEXT_ENCODING_INPUT_CSV,
    TEXT_ENCODING_OUTPUT_CSV,
    TEXT_NORMALIZE_COLUMNS,
    TEXT_REPAIR_COLUMNS,
)

logger = logging.getLogger(__name__)


def load_encoding_correction_map(
    input_csv: Path = TEXT_ENCODING_INPUT_CSV,
    output_csv: Path = TEXT_ENCODING_OUTPUT_CSV,
) -> dict[str, str]:
    """Load the original -> corrected label mapping once from disk."""
    if not input_csv.exists() or not output_csv.exists():
        logger.warning(
            "Text encoding lookup files not found; skipping character repair."
        )
        return {}

    issues = pl.read_csv(input_csv)
    corrections = pl.read_csv(output_csv)
    if issues.height != corrections.height:
        raise ValueError(
            f"Encoding lookup row mismatch: {issues.height} issues vs {corrections.height} corrections"
        )
    return dict(
        zip(
            issues["original_label"].to_list(), corrections["corrected_label"].to_list()
        )
    )


def rename_columns(df: pl.DataFrame) -> pl.DataFrame:
    return df.rename(RENAME_MAP)


def cast_types(df: pl.DataFrame) -> pl.DataFrame:
    return df.with_columns(
        pl.col(NUMERIC_COLUMNS).cast(pl.Float64),
        pl.col("trade_date").str.to_date("%Y-%m-%d"),
    )


def normalize_text(df: pl.DataFrame) -> pl.DataFrame:
    return df.with_columns(
        pl.col(TEXT_NORMALIZE_COLUMNS)
        .str.normalize("NFC")
        .str.strip_chars()
        .str.replace_all(r"\s+", " ")
        .str.to_uppercase(),
        pl.col("country_code").str.strip_chars().str.to_uppercase(),
    )


def repair_corrupted_characters(
    df: pl.DataFrame,
    correction_map: dict[str, str],
) -> pl.DataFrame:
    if not correction_map:
        return df
    return df.with_columns(
        [
            pl.col(col).replace_strict(correction_map, default=pl.col(col)).alias(col)
            for col in TEXT_REPAIR_COLUMNS
        ]
    )


def check_quality(
    df: pl.DataFrame, *, source_name: str = "<dataframe>"
) -> pl.DataFrame:
    """Validate mandatory Silver data contracts before writing partitioned Parquet."""
    for col in SILVER_REQUIRED_NON_NULL:
        null_count = df[col].null_count()
        if null_count > 0:
            raise ValueError(
                f"[{source_name}] Column '{col}' contains {null_count} NULL values"
            )

    for col in TEXT_NORMALIZE_COLUMNS + ["country_code"]:
        empty_count = df.filter(pl.col(col) == "").height
        if empty_count > 0:
            raise ValueError(
                f"[{source_name}] Column '{col}' contains {empty_count} empty strings"
            )

    return df


def transform_silver_frame(
    df: pl.DataFrame,
    correction_map: dict[str, str],
    *,
    source_name: str = "<dataframe>",
) -> pl.DataFrame:
    """Apply the full Bronze -> Silver transformation pipeline to a DataFrame."""
    df = rename_columns(df)
    df = cast_types(df)
    df = normalize_text(df)
    df = repair_corrupted_characters(df, correction_map)
    return check_quality(df, source_name=source_name)


def write_partitioned_parquet(df: pl.DataFrame, output_dir: Path) -> None:
    """Write a Silver DataFrame to ZSTD Hive-partitioned Parquet (year=/month=)."""
    df.lazy().sink_parquet(
        pl.PartitionBy(
            str(output_dir),
            key={
                "year": pl.col("trade_date").dt.year(),
                "month": pl.col("trade_date").dt.month(),
            },
            include_key=False,
        ),
        compression="zstd",
        mkdir=True,
    )


def run_silver(
    bronze_dir: Path = BRONZE_TRADE_DIR,
    silver_dir: Path = SILVER_TRADE_DIR,
    *,
    overwrite: bool = False,
) -> dict[str, int]:
    """Run Silver cleaning & partitioning from Bronze Parquet files."""
    start = time.perf_counter()
    silver_dir.mkdir(parents=True, exist_ok=True)

    if any(silver_dir.rglob("*.parquet")):
        if not overwrite:
            existing_count = sum(1 for _ in silver_dir.rglob("*.parquet"))
            logger.info(
                "Silver already populated (%d Parquet files); skipping (use --overwrite to rebuild).",
                existing_count,
            )
            return {
                "files_processed": 0,
                "files_skipped": existing_count,
                "rows_written": 0,
            }
        logger.info(
            "Clearing existing Silver directory for clean overwrite: %s", silver_dir
        )
        shutil.rmtree(silver_dir)
        silver_dir.mkdir(parents=True, exist_ok=True)

    files = sorted(bronze_dir.rglob("*.parquet"))
    if not files:
        raise FileNotFoundError(f"No Bronze .parquet files found in {bronze_dir}")

    correction_map = load_encoding_correction_map()
    total_rows = 0

    for source_file in files:
        df = pl.read_parquet(source_file)
        cleaned = transform_silver_frame(
            df, correction_map, source_name=source_file.name
        )
        write_partitioned_parquet(cleaned, silver_dir)
        total_rows += cleaned.height

    elapsed = time.perf_counter() - start
    logger.info(
        "Silver complete in %.2fs: files=%d rows_written=%d",
        elapsed,
        len(files),
        total_rows,
    )
    return {
        "files_processed": len(files),
        "files_skipped": 0,
        "rows_written": total_rows,
    }
