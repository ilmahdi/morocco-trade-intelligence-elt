"""Centralized paths and schema contracts for the data pipeline."""

from __future__ import annotations

from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parents[2]

RAW_TRADE_DIR = PROJECT_ROOT / "data" / "raw" / "trade"
RAW_WTO_HS_DIR = PROJECT_ROOT / "data" / "raw" / "reference" / "wto_hs"
BRONZE_TRADE_DIR = PROJECT_ROOT / "data" / "bronze" / "trade"
SILVER_TRADE_DIR = PROJECT_ROOT / "data" / "silver" / "trade"
SILVER_WTO_HS_PATH = (
    PROJECT_ROOT / "data" / "silver" / "reference" / "wto_hs_classification.parquet"
)
WAREHOUSE_PATH = PROJECT_ROOT / "data" / "warehouse" / "trade.duckdb"

WTO_HS_SC_CSV = RAW_WTO_HS_DIR / "WTO_HS_Classification_SC_FR.csv"
WTO_HS_ST_CSV = RAW_WTO_HS_DIR / "WTO_HS_Classification_ST_FR.csv"
WTO_HS_REVISION_COLUMNS: list[str] = [
    "hs_1992",
    "hs_1996",
    "hs_2002",
    "hs_2007",
    "hs_2012",
    "hs_2017",
    "hs_2022",
]

TEXT_ENCODING_INPUT_CSV = (
    PROJECT_ROOT
    / "data"
    / "quality"
    / "trade"
    / "text_encoding"
    / "input"
    / "text_encoding_issues.csv"
)
TEXT_ENCODING_OUTPUT_CSV = (
    PROJECT_ROOT
    / "data"
    / "quality"
    / "trade"
    / "text_encoding"
    / "output"
    / "text_encoding_corrections.csv"
)

DBT_PROJECT_DIR = PROJECT_ROOT / "dbt" / "trade"
DBT_PROFILES_DIR = PROJECT_ROOT / "dbt" / "trade"

EXPECTED_RAW_COLUMNS: list[str] = [
    "hs_chapter_code",
    "hs_chapter_label",
    "hs_product_code",
    "hs_product_label",
    "usage_group_code",
    "usage_group_label",
    "remarkable_product_code",
    "remarkable_product_label",
    "ctci_section_code",
    "ctci_section_label",
    "ctci_division_code",
    "ctci_division_label",
    "ctci_group_code",
    "ctci_group_label",
    "continent",
    "country_code",
    "country_name",
    "flow_code",
    "flow_label",
    "weight_kg",
    "value_dhs",
    "supplementary_unit",
    "date",
]

RENAME_MAP: dict[str, str] = {
    "date": "trade_date",
    "value_dhs": "trade_value_mad",
}

NUMERIC_COLUMNS: list[str] = [
    "weight_kg",
    "trade_value_mad",
    "supplementary_unit",
]

TEXT_NORMALIZE_COLUMNS: list[str] = [
    "hs_chapter_label",
    "hs_product_label",
    "usage_group_label",
    "remarkable_product_label",
    "ctci_section_label",
    "ctci_division_label",
    "ctci_group_label",
    "continent",
    "country_name",
    "flow_label",
]

TEXT_REPAIR_COLUMNS: list[str] = [
    "hs_chapter_label",
    "hs_product_label",
    "usage_group_label",
    "remarkable_product_label",
    "ctci_section_label",
    "ctci_division_label",
    "ctci_group_label",
]

SILVER_REQUIRED_NON_NULL: list[str] = [
    "trade_date",
    "flow_code",
    "flow_label",
]
