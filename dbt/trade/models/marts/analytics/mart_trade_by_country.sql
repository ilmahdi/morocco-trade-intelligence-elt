{{ config(materialized='table') }}

with by_country_year as (

    select
        d.year,
        max(d.is_partial_year::integer) = 1 as is_partial_year,
        c.country_code,
        c.country_name,
        c.current_continent as continent,
        c.is_special_partner,
        c.is_unknown,

        sum(case when fl.trade_direction = 'Import' then coalesce(f.trade_value_mad, 0) else 0 end) as import_value_mad,
        sum(case when fl.trade_direction = 'Export' then coalesce(f.trade_value_mad, 0) else 0 end) as export_value_mad,
        sum(case when fl.trade_direction = 'Import' then coalesce(f.weight_kg, 0) else 0 end) as import_weight_kg,
        sum(case when fl.trade_direction = 'Export' then coalesce(f.weight_kg, 0) else 0 end) as export_weight_kg,
        sum(case when fl.trade_direction = 'Import' and fl.is_direct_trade then coalesce(f.trade_value_mad, 0) else 0 end) as direct_import_value_mad,
        sum(case when fl.trade_direction = 'Export' and fl.is_direct_trade then coalesce(f.trade_value_mad, 0) else 0 end) as direct_export_value_mad,
        sum(case when fl.trade_direction = 'Import' and fl.is_temporary_admission then coalesce(f.trade_value_mad, 0) else 0 end) as atpa_import_value_mad,
        sum(case when fl.trade_direction = 'Export' and fl.is_temporary_admission then coalesce(f.trade_value_mad, 0) else 0 end) as atpa_export_value_mad

    from {{ ref('fact_trade') }} f
    inner join {{ ref('dim_date') }} d
        on f.date_key = d.date_key
    inner join {{ ref('dim_country') }} c
        on f.country_key = c.country_key
    inner join {{ ref('dim_flow') }} fl
        on f.flow_key = fl.flow_key
    group by
        d.year, c.country_code, c.country_name, c.current_continent,
        c.is_special_partner, c.is_unknown

),

ranked as (

    select
        *,
        import_value_mad + export_value_mad as total_trade_value_mad,
        export_value_mad - import_value_mad as trade_balance_mad,
        export_value_mad / nullif(import_value_mad, 0) * 100 as coverage_ratio_pct,
        import_value_mad / nullif(sum(import_value_mad) over (partition by year), 0) * 100 as import_share_pct,
        export_value_mad / nullif(sum(export_value_mad) over (partition by year), 0) * 100 as export_share_pct,
        rank() over (partition by year order by import_value_mad desc) as import_rank,
        rank() over (partition by year order by export_value_mad desc) as export_rank,
        rank() over (partition by year order by (import_value_mad + export_value_mad) desc) as total_trade_rank
    from by_country_year

)

select
    *,
    lag(total_trade_rank) over (partition by country_code order by year) as prev_total_trade_rank,
    lag(total_trade_rank) over (partition by country_code order by year) - total_trade_rank as rank_change,
    case
        when is_partial_year then null
        else (import_value_mad - lag(import_value_mad) over (partition by country_code order by year))
            / nullif(lag(import_value_mad) over (partition by country_code order by year), 0) * 100
    end as import_yoy_growth_pct,
    case
        when is_partial_year then null
        else (export_value_mad - lag(export_value_mad) over (partition by country_code order by year))
            / nullif(lag(export_value_mad) over (partition by country_code order by year), 0) * 100
    end as export_yoy_growth_pct
from ranked
order by year, total_trade_rank
