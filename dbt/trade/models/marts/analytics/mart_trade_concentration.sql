{{ config(materialized='table') }}

/*
    Calculates concentration measures by period, direction, and configured
    analytical dimension, with leading-entity context for BI exploration.
*/

with entity_values as (

    select
        d.year,
        fl.trade_direction,
        'country' as dimension_type,
        c.country_code as entity_code,
        c.country_name as entity_label,
        sum(f.trade_value_mad) as entity_value_mad
    from {{ ref('fact_trade') }} f
    inner join {{ ref('dim_date') }} d on f.date_key = d.date_key
    inner join {{ ref('dim_flow') }} fl on f.flow_key = fl.flow_key
    inner join {{ ref('dim_country') }} c on f.country_key = c.country_key
    where f.trade_value_mad > 0
      and not c.is_unknown
      and not c.is_special_partner
    group by 1, 2, 3, 4, 5

    union all

    select
        d.year,
        fl.trade_direction,
        'hs_product' as dimension_type,
        p.hs_product_code as entity_code,
        p.current_hs_product_label as entity_label,
        sum(f.trade_value_mad) as entity_value_mad
    from {{ ref('fact_trade') }} f
    inner join {{ ref('dim_date') }} d on f.date_key = d.date_key
    inner join {{ ref('dim_flow') }} fl on f.flow_key = fl.flow_key
    inner join {{ ref('dim_product') }} p on f.product_key = p.product_key
    where f.trade_value_mad > 0
      and not p.is_unknown
    group by 1, 2, 3, 4, 5

    union all

    select
        d.year,
        fl.trade_direction,
        'hs_chapter' as dimension_type,
        p.hs_chapter_code as entity_code,
        p.hs_chapter_label as entity_label,
        sum(f.trade_value_mad) as entity_value_mad
    from {{ ref('fact_trade') }} f
    inner join {{ ref('dim_date') }} d on f.date_key = d.date_key
    inner join {{ ref('dim_flow') }} fl on f.flow_key = fl.flow_key
    inner join {{ ref('dim_product') }} p on f.product_key = p.product_key
    where f.trade_value_mad > 0
      and not p.is_unknown
    group by 1, 2, 3, 4, 5

    union all

    select
        d.year,
        fl.trade_direction,
        'usage_group' as dimension_type,
        p.usage_group_code as entity_code,
        p.usage_group_label as entity_label,
        sum(f.trade_value_mad) as entity_value_mad
    from {{ ref('fact_trade') }} f
    inner join {{ ref('dim_date') }} d on f.date_key = d.date_key
    inner join {{ ref('dim_flow') }} fl on f.flow_key = fl.flow_key
    inner join {{ ref('dim_product') }} p on f.product_key = p.product_key
    where f.trade_value_mad > 0
      and not p.is_unknown
    group by 1, 2, 3, 4, 5

),

shares as (

    select
        year,
        trade_direction,
        dimension_type,
        entity_code,
        entity_label,
        entity_value_mad,
        entity_value_mad / nullif(sum(entity_value_mad) over (partition by year, trade_direction, dimension_type), 0) as market_share,
        row_number() over (partition by year, trade_direction, dimension_type order by entity_value_mad desc, entity_code asc) as entity_rank
    from entity_values
    where entity_value_mad > 0

),

aggregated as (

    select
        year,
        trade_direction,
        dimension_type,
        count(*) as active_entities_count,
        sum(entity_value_mad) as total_value_mad,
        sum(power(market_share, 2)) as hhi_normalized,
        sum(power(market_share * 100.0, 2)) as hhi,
        1.0 / nullif(sum(power(market_share, 2)), 0) as effective_num_entities,
        max(case when entity_rank = 1 then entity_code end) as top_1_entity_code,
        max(case when entity_rank = 1 then entity_label end) as top_1_entity_label,
        sum(case when entity_rank = 1 then market_share else 0 end) * 100 as top_1_share_pct,
        sum(case when entity_rank <= 5 then market_share else 0 end) * 100 as top_5_share_pct,
        sum(case when entity_rank <= 10 then market_share else 0 end) * 100 as top_10_share_pct
    from shares
    group by 1, 2, 3

)

select
    *,
    case
        when hhi < 1500 then 'Unconcentrated (<1500)'
        when hhi < 2500 then 'Moderately Concentrated (1500-2500)'
        else 'Highly Concentrated (>=2500)'
    end as concentration_level
from aggregated
order by year, dimension_type, trade_direction
