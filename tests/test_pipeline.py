"""Unit tests for Bronze ingestion and Silver transformation contracts."""

from __future__ import annotations

import gzip
from datetime import date
from pathlib import Path

import polars as pl
import pytest

from trade.bronze import ingest_file
from trade.config import EXPECTED_RAW_COLUMNS, WTO_HS_REVISION_COLUMNS
from trade.reference import build_wto_hs_frame
from trade.silver import transform_silver_frame


def _sample_raw_row(**overrides: str | None) -> dict[str, str | None]:
    row: dict[str, str | None] = {col: "TEST" for col in EXPECTED_RAW_COLUMNS}
    row.update(
        {
            "hs_chapter_code": "03",
            "hs_product_code": "0301991970",
            "hs_product_label": "  poissons   d¿eau douce  ",
            "country_code": " fr ",
            "country_name": " france ",
            "continent": " europe ",
            "flow_code": "14",
            "flow_label": " importations caf ",
            "weight_kg": "123.45",
            "value_dhs": "6789.10",
            "supplementary_unit": "10.0",
            "date": "2026-06-28",
        }
    )
    row.update(overrides)
    return row


def test_bronze_ingest_preserves_leading_zeros_and_uses_removesuffix(
    tmp_path: Path,
) -> None:
    raw_file = tmp_path / "export_2026_6.csv.gz"
    out_dir = tmp_path / "bronze"
    out_dir.mkdir()

    row = _sample_raw_row()
    header = ";".join(EXPECTED_RAW_COLUMNS)
    line = ";".join(v or "" for v in row.values())
    with gzip.open(raw_file, "wt", encoding="utf-8") as f:
        f.write(f"{header}\n{line}\n")

    written, count = ingest_file(raw_file, out_dir)
    assert written is True
    assert count == 1

    # Notice: .strip('.csv.gz') would have turned 'export_2026_6.csv.gz' into 'export_2026_6',
    # and would corrupt names ending in c/s/v/g/z. removesuffix handles it cleanly.
    parquet_path = out_dir / "export_2026_6.parquet"
    assert parquet_path.exists()

    df = pl.read_parquet(parquet_path)
    assert df["hs_chapter_code"][0] == "03"
    assert df["hs_product_code"][0] == "0301991970"

    # Idempotent skip when overwrite=False
    written_again, count_again = ingest_file(raw_file, out_dir, overwrite=False)
    assert written_again is False
    assert count_again == 0


def test_bronze_ingest_rejects_bad_schema(tmp_path: Path) -> None:
    raw_file = tmp_path / "bad.csv.gz"
    out_dir = tmp_path / "bronze"
    out_dir.mkdir()
    with gzip.open(raw_file, "wt", encoding="utf-8") as f:
        f.write("a;b;c\n1;2;3\n")

    with pytest.raises(ValueError, match="Unexpected schema"):
        ingest_file(raw_file, out_dir)


def test_silver_transform_normalizes_casts_and_repairs() -> None:
    raw_df = pl.DataFrame([_sample_raw_row()], strict=False)
    correction_map = {"POISSONS D¿EAU DOUCE": "POISSONS D'EAU DOUCE"}

    silver = transform_silver_frame(raw_df, correction_map, source_name="unit_test")

    assert silver["trade_date"][0] == date(2026, 6, 28)
    assert silver["trade_value_mad"][0] == pytest.approx(6789.10)
    assert silver["weight_kg"][0] == pytest.approx(123.45)
    assert silver["hs_chapter_code"][0] == "03"
    assert silver["country_code"][0] == "FR"
    assert silver["hs_product_label"][0] == "POISSONS D'EAU DOUCE"
    assert silver["flow_label"][0] == "IMPORTATIONS CAF"


def test_silver_quality_check_rejects_null_flow_code() -> None:
    raw_df = pl.DataFrame([_sample_raw_row(flow_code=None)], strict=False)
    with pytest.raises(ValueError, match="flow_code"):
        transform_silver_frame(raw_df, {}, source_name="unit_test")


def test_wto_hs_reference_cleans_nbsp_and_decodes_status(tmp_path: Path) -> None:
    sc_csv = tmp_path / "sc.csv"
    st_csv = tmp_path / "st.csv"
    revs = ",".join(["U"] * 6 + ["R"])
    rev_headers = ",".join(WTO_HS_REVISION_COLUMNS)

    sc_csv.write_text(
        f"hs_code,sector,{rev_headers},self-contained_description_fr\n"
        f'"0101",Ag,{revs},"Chevaux,\u00a0ânes  et mulets"\n'
        f'"010190",Ag,{revs},"Mulets et bardots, vivants"\n',
        encoding="utf-8-sig",
    )
    st_csv.write_text(
        f"hs_code,sector,{rev_headers},standard_description_fr\n"
        f'"0101",Ag,{revs},"Chevaux, ânes, mulets et bardots, vivants."\n'
        f'"010190",Ag,{revs},"- Autres"\n',
        encoding="utf-8-sig",
    )

    df = build_wto_hs_frame(sc_csv, st_csv)
    assert df.height == 2
    assert df["hs_level"].to_list() == [4, 6]
    assert df["hs_2022_status_label"].to_list() == ["Reused", "Reused"]
    assert df["description_sc_fr"][0] == "Chevaux, ânes et mulets"
    assert df["description_st_fr"][1] == "- Autres"
