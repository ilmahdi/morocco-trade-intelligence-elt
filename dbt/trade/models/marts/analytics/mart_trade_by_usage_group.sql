{{ config(materialized='table') }}

with by_usage_year as (

    select
        d.year,
        max(d.is_partial_year::integer) = 1 as is_partial_year,
        p.usage_group_code,
        p.usage_group_label,
        (p.usage_group_code = '2') as is_energy_group,

        sum(case when fl.trade_direction = 'Import' then coalesce(f.trade_value_mad, 0) else 0 end) as import_value_mad,
        sum(case when fl.trade_direction = 'Export' then coalesce(f.trade_value_mad, 0) else 0 end) as export_value_mad,
        sum(case when fl.trade_direction = 'Import' then coalesce(f.weight_kg, 0) else 0 end) as import_weight_kg,
        sum(case when fl.trade_direction = 'Export' then coalesce(f.weight_kg, 0) else 0 end) as export_weight_kg,
        sum(case when fl.trade_direction = 'Import' and fl.is_direct_trade then coalesce(f.trade_value_mad, 0) else 0 end) as direct_import_value_mad,
        sum(case when fl.trade_direction = 'Export' and fl.is_direct_trade then coalesce(f.trade_value_mad, 0) else 0 end) as direct_export_value_mad,
        sum(case when fl.trade_direction = 'Import' and fl.is_temporary_admission then coalesce(f.trade_value_mad, 0) else 0 end) as atpa_import_value_mad,
        sum(case when fl.trade_direction = 'Export' and fl.is_temporary_admission then coalesce(f.trade_value_mad, 0) else 0 end) as atpa_export_value_mad

    from {{ ref('fact_trade') }} f
    inner join {{ ref('dim_date') }} d on f.date_key = d.date_key
    inner join {{ ref('dim_product') }} p on f.product_key = p.product_key
    inner join {{ ref('dim_flow') }} fl on f.flow_key = fl.flow_key
    group by d.year, p.usage_group_code, p.usage_group_label

)

select
    *,
    import_value_mad + export_value_mad as total_trade_value_mad,
    export_value_mad - import_value_mad as trade_balance_mad,
    export_value_mad / nullif(import_value_mad, 0) * 100 as coverage_ratio_pct,
    import_value_mad / nullif(import_weight_kg, 0) as avg_import_unit_value_mad_per_kg,
    export_value_mad / nullif(export_weight_kg, 0) as avg_export_unit_value_mad_per_kg,
    import_value_mad / nullif(sum(import_value_mad) over (partition by year), 0) * 100 as import_share_pct,
    export_value_mad / nullif(sum(export_value_mad) over (partition by year), 0) * 100 as export_share_pct,
    case
        when is_partial_year then null
        else (import_value_mad - lag(import_value_mad) over (partition by usage_group_code order by year))
            / nullif(lag(import_value_mad) over (partition by usage_group_code order by year), 0) * 100
    end as import_yoy_growth_pct,
    case
        when is_partial_year then null
        else (export_value_mad - lag(export_value_mad) over (partition by usage_group_code order by year))
            / nullif(lag(export_value_mad) over (partition by usage_group_code order by year), 0) * 100
    end as export_yoy_growth_pct
from by_usage_year
order by year, usage_group_code
