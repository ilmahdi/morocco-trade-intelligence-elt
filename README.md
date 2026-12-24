# Morocco Trade Intelligence

An end-to-end data engineering pipeline that prepares Moroccan trade data for analysis and business intelligence.

## Data source and scale

Trade data is sourced from the **Office des Changes**. Updates are typically released in batches every three months, meaning the latest available reporting period may lag behind the publication date.

The current snapshot contains **16.7 million records** across **342 monthly source files**, covering January 1998 through June 2026.

**Note:**: The data collection process is not included in this repository.

## Architecture

```text
Locally available source files
             ↓
Raw → Bronze → Silver → dbt Gold warehouse → BI / analysis
```

- **Raw:** original source files, retained as inputs.
- **Bronze:** schema-validated source data stored as compressed Parquet.
- **Silver:** normalized and typed Parquet, partitioned by year and month.
- **Gold:** DuckDB warehouse with dbt staging, dimensions, facts, and marts.
- **Quality:** reconciliation and dbt tests validate the pipeline outputs.

The Gold warehouse uses a star schema with a trade fact table and date, partner, product, and movement-category dimensions. Analytical marts support time trends, trade balances, partner and product analysis, concentration measures, and more.

## Technology

- Python 3.13+
- Polars
- Parquet with ZSTD compression
- DuckDB
- dbt Core and dbt-duckdb
- uv, pytest, and Ruff

## Project layout

```text
src/trade/            Python ingestion, transformation, and orchestration
dbt/trade/            SQL models, seeds, tests, and dbt configuration
tests/                Python unit tests
data/                 Local source files and generated outputs (not in Git)
```

## Setup

Install the project and development tools:

```bash
uv sync --all-groups
```

Place input files locally in:

```text
data/raw/trade/                         monthly .csv.gz trade files
data/raw/reference/wto_hs/              reference classification CSV files
```

The source files are not included in this repository. A fresh clone requires the trade inputs to be collected and placed in the designated data directories, following the required formats, before running the full pipeline.

## Run the pipeline

Run commands from the repository root:

```bash
make all        # Run Bronze, Silver, reference, Gold, docs, and quality stages
make bronze     # Ingest raw trade files
make silver     # Clean and partition trade data
make reference  # Build the reference Parquet file
make gold       # Run dbt seed, models, and tests
make quality    # Reconcile Bronze, Silver, and Gold
make docs       # Generate dbt documentation
```

## Tests and documentation

```bash
make test
make lint
make docs-serve
```
