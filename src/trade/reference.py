"""Reference dataset ingestion and standardization."""

from __future__ import annotations

import logging
import time
from pathlib import Path

import polars as pl

from trade.config import (
    SILVER_WTO_HS_PATH,
    WTO_HS_REVISION_COLUMNS,
    WTO_HS_SC_CSV,
    WTO_HS_ST_CSV,
)

logger = logging.getLogger(__name__)

VALID_STATUS_CODES = {"U", "R", "N", "-"}
STATUS_LABELS: dict[str, str] = {
    "U": "Unchanged",
    "R": "Reused",
    "N": "New",
    "-": "Not in force",
}


def _clean_text_expr(col_name: str) -> pl.Expr:
    return (
        pl.col(col_name)
        .str.normalize("NFC")
        .str.replace_all("\u00a0", " ")
        .str.replace_all(r"\s+", " ")
        .str.strip_chars()
    )


def build_wto_hs_frame(sc_csv: Path, st_csv: Path) -> pl.DataFrame:
    """Load, validate, normalize, and combine reference CSV inputs."""
    sc = pl.read_csv(sc_csv, infer_schema=False)
    st = pl.read_csv(st_csv, infer_schema=False)

    expected_sc_cols = [
        "hs_code",
        "sector",
        *WTO_HS_REVISION_COLUMNS,
        "self-contained_description_fr",
    ]
    expected_st_cols = [
        "hs_code",
        "sector",
        *WTO_HS_REVISION_COLUMNS,
        "standard_description_fr",
    ]

    if sc.columns != expected_sc_cols:
        raise ValueError(f"Unexpected schema in {sc_csv.name}: {sc.columns}")
    if st.columns != expected_st_cols:
        raise ValueError(f"Unexpected schema in {st_csv.name}: {st.columns}")

    if sc["hs_code"].n_unique() != sc.height:
        raise ValueError(f"Duplicate hs_code values found in {sc_csv.name}")
    if st["hs_code"].n_unique() != st.height:
        raise ValueError(f"Duplicate hs_code values found in {st_csv.name}")

    combined = (
        sc.rename({"self-contained_description_fr": "description_sc_fr"})
        .join(
            st.select(
                [
                    "hs_code",
                    pl.col("standard_description_fr").alias("description_st_fr"),
                ]
            ),
            on="hs_code",
            how="full",
            coalesce=True,
        )
        .with_columns(
            pl.col("hs_code").str.strip_chars(),
            pl.col("sector").str.strip_chars(),
            *[
                pl.col(c).str.strip_chars().str.to_uppercase()
                for c in WTO_HS_REVISION_COLUMNS
            ],
            _clean_text_expr("description_sc_fr").alias("description_sc_fr"),
            _clean_text_expr("description_st_fr").alias("description_st_fr"),
        )
        .with_columns(
            pl.col("hs_code").str.len_chars().cast(pl.Int32).alias("hs_level"),
            pl.col("hs_2022")
            .replace_strict(STATUS_LABELS, default="Unknown")
            .alias("hs_2022_status_label"),
        )
        .sort("hs_code")
    )

    if combined["hs_code"].null_count() > 0:
        raise ValueError("WTO HS reference contains NULL hs_code values")

    for col in WTO_HS_REVISION_COLUMNS:
        bad_vals = set(combined[col].unique().to_list()) - VALID_STATUS_CODES
        if bad_vals:
            raise ValueError(f"Unexpected status codes in {col}: {sorted(bad_vals)}")

    if combined.height != sc.height or combined.height != st.height:
        raise ValueError(
            f"WTO SC/ST key mismatch: sc={sc.height}, st={st.height}, joined={combined.height}"
        )

    return combined.select(
        [
            "hs_code",
            "hs_level",
            "sector",
            *WTO_HS_REVISION_COLUMNS,
            "hs_2022_status_label",
            "description_sc_fr",
            "description_st_fr",
        ]
    )


def run_reference(
    sc_csv: Path = WTO_HS_SC_CSV,
    st_csv: Path = WTO_HS_ST_CSV,
    output_path: Path = SILVER_WTO_HS_PATH,
    *,
    overwrite: bool = False,
) -> dict[str, int]:
    """Build the standardized reference Parquet output."""
    start = time.perf_counter()
    if output_path.exists() and not overwrite:
        logger.info(
            "Silver WTO HS reference already exists (%s); skipping.", output_path
        )
        return {"rows_written": 0, "skipped": 1}

    df = build_wto_hs_frame(sc_csv, st_csv)
    output_path.parent.mkdir(parents=True, exist_ok=True)
    df.write_parquet(output_path, compression="zstd")

    elapsed = time.perf_counter() - start
    logger.info(
        "Reference WTO HS complete in %.2fs: rows=%d -> %s",
        elapsed,
        df.height,
        output_path,
    )
    return {"rows_written": df.height, "skipped": 0}
