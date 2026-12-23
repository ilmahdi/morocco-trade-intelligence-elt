{{ config(materialized='table') }}

/*
    Calculates seasonal indices from complete reporting periods so incomplete
    periods do not distort comparisons.
*/

with monthly_full_years as (

    select
        d.year,
        d.month_number,
        d.month_name,
        d.quarter,
        d.quarter_label,
        fl.trade_direction,
        sum(coalesce(f.trade_value_mad, 0)) as trade_value_mad,
        sum(coalesce(f.weight_kg, 0)) as weight_kg
    from {{ ref('fact_trade') }} f
    inner join {{ ref('dim_date') }} d on f.date_key = d.date_key
    inner join {{ ref('dim_flow') }} fl on f.flow_key = fl.flow_key
    where not d.is_partial_year
    group by d.year, d.month_number, d.month_name, d.quarter, d.quarter_label, fl.trade_direction

),

month_stats as (

    select
        month_number,
        month_name,
        quarter,
        quarter_label,
        trade_direction,
        count(*) as full_years_count,
        avg(trade_value_mad) as avg_monthly_value_mad,
        min(trade_value_mad) as min_monthly_value_mad,
        max(trade_value_mad) as max_monthly_value_mad,
        avg(weight_kg) as avg_monthly_weight_kg
    from monthly_full_years
    group by month_number, month_name, quarter, quarter_label, trade_direction

)

select
    *,
    avg_monthly_value_mad / nullif(avg(avg_monthly_value_mad) over (partition by trade_direction), 0) * 100 as value_seasonal_index,
    avg_monthly_weight_kg / nullif(avg(avg_monthly_weight_kg) over (partition by trade_direction), 0) * 100 as weight_seasonal_index,
    avg_monthly_value_mad / nullif(sum(avg_monthly_value_mad) over (partition by trade_direction), 0) * 100 as share_of_annual_avg_pct
from month_stats
order by trade_direction, month_number
