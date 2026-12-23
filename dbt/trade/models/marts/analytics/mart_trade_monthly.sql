{{ config(materialized='table') }}

with monthly as (

    select
        d.date_key,
        d.trade_date,
        d.year,
        d.quarter,
        d.quarter_label,
        d.month_number,
        d.month_name,
        d.year_month,
        d.year_month_sort,
        d.is_partial_year,

        count(*) as fact_row_count,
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
    group by
        d.date_key, d.trade_date, d.year, d.quarter, d.quarter_label,
        d.month_number, d.month_name, d.year_month, d.year_month_sort, d.is_partial_year

),

with_ytd as (

    select
        *,
        export_value_mad - import_value_mad as trade_balance_mad,
        direct_export_value_mad - direct_import_value_mad as direct_trade_balance_mad,
        atpa_export_value_mad - atpa_import_value_mad as atpa_trade_balance_mad,
        export_value_mad / nullif(import_value_mad, 0) * 100 as coverage_ratio_pct,
        import_value_mad + export_value_mad as total_trade_value_mad,

        -- YTD cumulative sums within each calendar year
        sum(import_value_mad) over (partition by year order by month_number rows between unbounded preceding and current row) as ytd_import_value_mad,
        sum(export_value_mad) over (partition by year order by month_number rows between unbounded preceding and current row) as ytd_export_value_mad,
        sum(export_value_mad - import_value_mad) over (partition by year order by month_number rows between unbounded preceding and current row) as ytd_trade_balance_mad,

        -- Month-over-Month growth
        (import_value_mad - lag(import_value_mad, 1) over (order by trade_date))
            / nullif(lag(import_value_mad, 1) over (order by trade_date), 0) * 100 as import_mom_growth_pct,
        (export_value_mad - lag(export_value_mad, 1) over (order by trade_date))
            / nullif(lag(export_value_mad, 1) over (order by trade_date), 0) * 100 as export_mom_growth_pct,

        -- Year-over-Year growth (same month previous year)
        (import_value_mad - lag(import_value_mad, 12) over (order by trade_date))
            / nullif(lag(import_value_mad, 12) over (order by trade_date), 0) * 100 as import_yoy_growth_pct,
        (export_value_mad - lag(export_value_mad, 12) over (order by trade_date))
            / nullif(lag(export_value_mad, 12) over (order by trade_date), 0) * 100 as export_yoy_growth_pct

    from monthly

)

select
    *,
    (ytd_import_value_mad - lag(ytd_import_value_mad, 12) over (order by trade_date))
        / nullif(lag(ytd_import_value_mad, 12) over (order by trade_date), 0) * 100 as ytd_import_yoy_growth_pct,
    (ytd_export_value_mad - lag(ytd_export_value_mad, 12) over (order by trade_date))
        / nullif(lag(ytd_export_value_mad, 12) over (order by trade_date), 0) * 100 as ytd_export_yoy_growth_pct
from with_ytd
order by trade_date
