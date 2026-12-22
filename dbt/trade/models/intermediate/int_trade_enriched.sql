select
    -- Surrogate foreign keys (deterministic, zero join fan-out)
    cast(strftime(trade_date, '%Y%m%d') as integer) as date_key,

    case
        when country_code is null then cast(-1 as bigint)
        else {{ generate_surrogate_key(['country_code', 'country_name', 'continent']) }}
    end as country_key,

    case
        when flow_code is null then cast(-1 as bigint)
        else {{ generate_surrogate_key(['flow_code', 'flow_label']) }}
    end as flow_key,

    case
        when hs_product_code is null then cast(-1 as bigint)
        else {{ generate_surrogate_key([
            'hs_product_code', 'hs_product_label',
            'hs_chapter_code', 'hs_chapter_label',
            'usage_group_code', 'usage_group_label',
            'remarkable_product_code', 'remarkable_product_label',
            'ctci_section_code', 'ctci_section_label',
            'ctci_division_code', 'ctci_division_label',
            'ctci_group_code', 'ctci_group_label'
        ]) }}
    end as product_key,

    -- Business grain / degenerate keys
    trade_date,
    hs_product_code,
    country_code,
    flow_code,

    -- Measures
    weight_kg,
    trade_value_mad,
    supplementary_unit,

    -- Data quality flags
    (weight_kg is null and trade_value_mad is null) as is_measures_null,
    (coalesce(weight_kg, 0) = 0 and coalesce(trade_value_mad, 0) = 0 and weight_kg is not null) as is_zero_weight_and_value,
    (country_code is null) as has_missing_country,
    (hs_product_code is null) as has_missing_product

from {{ ref('stg_trade') }}
