{{ config(materialized='table') }}

with yearly as (

    select
        d.year,
        max(d.reporting_months_in_year) as reporting_months_in_year,
        bool_or(d.is_partial_year) as is_partial_year,

        count(*) as fact_row_count,
        count(distinct case when f.country_key != -1 then f.country_code end) as distinct_active_countries,
        count(distinct case when f.product_key != -1 then f.hs_product_code end) as distinct_active_products,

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
    inner join {{ ref('dim_flow') }} fl
        on f.flow_key = fl.flow_key
    group by d.year

),

ytd_same_period as (

    select
        year,
        ytd_import_yoy_growth_pct as same_period_import_yoy_growth_pct,
        ytd_export_yoy_growth_pct as same_period_export_yoy_growth_pct
    from {{ ref('mart_trade_monthly') }}
    qualify row_number() over (partition by year order by month_number desc) = 1

)

select
    y.year,
    y.reporting_months_in_year,
    y.is_partial_year,
    y.fact_row_count,
    y.distinct_active_countries,
    y.distinct_active_products,

    y.import_value_mad,
    y.export_value_mad,
    y.import_value_mad + y.export_value_mad as total_trade_value_mad,
    y.export_value_mad - y.import_value_mad as trade_balance_mad,
    y.export_value_mad / nullif(y.import_value_mad, 0) * 100 as coverage_ratio_pct,

    y.import_weight_kg,
    y.export_weight_kg,
    y.import_value_mad / nullif(y.import_weight_kg, 0) as avg_import_unit_value_mad_per_kg,
    y.export_value_mad / nullif(y.export_weight_kg, 0) as avg_export_unit_value_mad_per_kg,

    y.direct_import_value_mad,
    y.direct_export_value_mad,
    y.direct_export_value_mad - y.direct_import_value_mad as direct_trade_balance_mad,
    y.atpa_import_value_mad,
    y.atpa_export_value_mad,
    y.atpa_export_value_mad - y.atpa_import_value_mad as atpa_trade_balance_mad,
    y.atpa_import_value_mad / nullif(y.import_value_mad, 0) * 100 as atpa_import_share_pct,
    y.atpa_export_value_mad / nullif(y.export_value_mad, 0) * 100 as atpa_export_share_pct,

    case
        when y.is_partial_year then null
        else (y.import_value_mad - lag(y.import_value_mad) over (order by y.year))
            / nullif(lag(y.import_value_mad) over (order by y.year), 0) * 100
    end as import_yoy_growth_pct,
    case
        when y.is_partial_year then null
        else (y.export_value_mad - lag(y.export_value_mad) over (order by y.year))
            / nullif(lag(y.export_value_mad) over (order by y.year), 0) * 100
    end as export_yoy_growth_pct,

    sp.same_period_import_yoy_growth_pct,
    sp.same_period_export_yoy_growth_pct

from yearly y
left join ytd_same_period sp
    on y.year = sp.year
order by y.year
