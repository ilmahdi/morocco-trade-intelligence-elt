{{ config(materialized='table') }}

with by_regime_year as (

    select
        d.year,
        max(d.is_partial_year::integer) = 1 as is_partial_year,
        fl.flow_code,
        fl.flow_label,
        fl.trade_direction,
        fl.customs_regime,
        fl.is_temporary_admission,
        fl.is_direct_trade,
        fl.valuation_basis,

        count(*) as fact_row_count,
        sum(coalesce(f.trade_value_mad, 0)) as trade_value_mad,
        sum(coalesce(f.weight_kg, 0)) as weight_kg,
        sum(coalesce(f.supplementary_unit, 0)) as supplementary_unit

    from {{ ref('fact_trade') }} f
    inner join {{ ref('dim_date') }} d on f.date_key = d.date_key
    inner join {{ ref('dim_flow') }} fl on f.flow_key = fl.flow_key
    group by
        d.year, fl.flow_code, fl.flow_label, fl.trade_direction,
        fl.customs_regime, fl.is_temporary_admission, fl.is_direct_trade, fl.valuation_basis

)

select
    *,
    trade_value_mad / nullif(sum(trade_value_mad) over (partition by year, trade_direction), 0) * 100 as share_of_direction_value_pct,
    trade_value_mad / nullif(sum(trade_value_mad) over (partition by year), 0) * 100 as share_of_total_trade_value_pct,
    trade_value_mad / nullif(weight_kg, 0) as avg_unit_value_mad_per_kg,
    case
        when is_partial_year then null
        else (trade_value_mad - lag(trade_value_mad) over (partition by flow_code order by year))
            / nullif(lag(trade_value_mad) over (partition by flow_code order by year), 0) * 100
    end as yoy_growth_pct
from by_regime_year
order by year, flow_code
