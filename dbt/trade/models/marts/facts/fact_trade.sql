{{ config(
    materialized='incremental',
    incremental_strategy='delete+insert',
    unique_key='trade_date',
    on_schema_change='append_new_columns'
) }}

/*
    Grain: One row per declared business-key combination.
    Retains the declared source grain and uses a stable ordering for analytical scans.
*/

select
    date_key,
    country_key,
    flow_key,
    product_key,

    -- Business grain / degenerate keys
    trade_date,
    hs_product_code,
    country_code,
    flow_code,

    -- Additive measures
    weight_kg,
    trade_value_mad,
    supplementary_unit,

    -- Data quality flags
    is_measures_null,
    is_zero_weight_and_value,
    has_missing_country,
    has_missing_product

from {{ ref('int_trade_enriched') }}
{% if is_incremental() %}
where trade_date >= (
    select coalesce(
        max(trade_date) - interval '{{ var("trade_incremental_lookback_days", 35) }} days',
        cast('1900-01-01' as date)
    )
    from {{ this }}
)
{% endif %}
order by trade_date, flow_key
