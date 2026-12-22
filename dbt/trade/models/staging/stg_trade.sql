{{ config(materialized='view') }}

with source as (

    select *
    from read_parquet(
        '{{ var("silver_trade_path") }}',
        hive_partitioning = false,
        union_by_name = true
    )

),

standardized as (

    select
        -- Date
        cast(trade_date as date) as trade_date,

        -- HS Product classification
        {{ clean_string('hs_chapter_code') }} as hs_chapter_code,
        {{ clean_string('hs_chapter_label') }} as hs_chapter_label,
        {{ clean_string('hs_product_code') }} as hs_product_code,
        {{ clean_string('hs_product_label') }} as hs_product_label,

        -- Usage group classification
        {{ clean_string('usage_group_code') }} as usage_group_code,
        {{ clean_string('usage_group_label') }} as usage_group_label,

        -- Remarkable product classification
        {{ clean_string('remarkable_product_code') }} as remarkable_product_code,
        {{ clean_string('remarkable_product_label') }} as remarkable_product_label,

        -- CTCI (SITC) classification
        {{ clean_string('ctci_section_code') }} as ctci_section_code,
        {{ clean_string('ctci_section_label') }} as ctci_section_label,
        {{ clean_string('ctci_division_code') }} as ctci_division_code,
        {{ clean_string('ctci_division_label') }} as ctci_division_label,
        {{ clean_string('ctci_group_code') }} as ctci_group_code,
        {{ clean_string('ctci_group_label') }} as ctci_group_label,

        -- Geography
        {{ clean_string('continent') }} as continent,
        {{ clean_string('country_code') }} as country_code,
        {{ clean_string('country_name') }} as country_name,

        -- Customs flow
        {{ clean_string('flow_code') }} as flow_code,
        {{ clean_string('flow_label') }} as flow_label,

        -- Measures
        cast(weight_kg as double) as weight_kg,
        cast(trade_value_mad as double) as trade_value_mad,
        cast(supplementary_unit as double) as supplementary_unit

    from source

)

select * from standardized
