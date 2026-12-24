# Morocco Trade dbt Project

This dbt project builds the Gold analytical warehouse for the Morocco Trade
Intelligence pipeline.

Run it from the repository root:

```bash
uv run dbt debug --project-dir dbt/trade --profiles-dir dbt/trade
uv run dbt seed --project-dir dbt/trade --profiles-dir dbt/trade
uv run dbt run --project-dir dbt/trade --profiles-dir dbt/trade
uv run dbt test --project-dir dbt/trade --profiles-dir dbt/trade
uv run dbt docs generate --project-dir dbt/trade --profiles-dir dbt/trade
```

The default warehouse is `data/warehouse/trade.duckdb`. Override it with
`DBT_DUCKDB_PATH`. Override Silver paths with `SILVER_TRADE_PATH` and
`SILVER_WTO_HS_PATH` when running from a different workspace layout.
