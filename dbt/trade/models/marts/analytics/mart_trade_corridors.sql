{{ config(materialized='table') }}

/*
    Aggregates partner-to-classification corridors for flow visualizations and
    analytical drill-through without repeatedly scanning the detailed fact table.
*/

with usage_by_corridor as (

    select
        d.year,
        c.country_code,
        p.hs_chapter_code,
        p.usage_group_code,
        p.usage_group_label,
        sum(coalesce(f.trade_value_mad, 0)) as usage_trade_value_mad
    from {{ ref('fact_trade') }} f
    inner join {{ ref('dim_date') }} d on f.date_key = d.date_key
    inner join {{ ref('dim_country') }} c on f.country_key = c.country_key
    inner join {{ ref('dim_product') }} p on f.product_key = p.product_key
    group by 1, 2, 3, 4, 5

),

primary_usage as (

    select
        year,
        country_code,
        hs_chapter_code,
        usage_group_code as primary_usage_group_code,
        usage_group_label as primary_usage_group_label
    from usage_by_corridor
    qualify row_number() over (
        partition by year, country_code, hs_chapter_code
        order by usage_trade_value_mad desc, usage_group_code asc
    ) = 1

),

corridors as (

    select
        d.year,
        max(d.is_partial_year::integer) = 1 as is_partial_year,
        c.country_code,
        c.country_name,
        c.current_continent as continent,
        c.is_special_partner,
        p.hs_chapter_code,
        p.hs_chapter_label,

        sum(case when fl.trade_direction = 'Import' then coalesce(f.trade_value_mad, 0) else 0 end) as import_value_mad,
        sum(case when fl.trade_direction = 'Export' then coalesce(f.trade_value_mad, 0) else 0 end) as export_value_mad,
        sum(case when fl.trade_direction = 'Import' then coalesce(f.weight_kg, 0) else 0 end) as import_weight_kg,
        sum(case when fl.trade_direction = 'Export' then coalesce(f.weight_kg, 0) else 0 end) as export_weight_kg

    from {{ ref('fact_trade') }} f
    inner join {{ ref('dim_date') }} d on f.date_key = d.date_key
    inner join {{ ref('dim_country') }} c on f.country_key = c.country_key
    inner join {{ ref('dim_product') }} p on f.product_key = p.product_key
    inner join {{ ref('dim_flow') }} fl on f.flow_key = fl.flow_key
    group by
        d.year, c.country_code, c.country_name, c.current_continent, c.is_special_partner,
        p.hs_chapter_code, p.hs_chapter_label

)

select
    co.year,
    co.is_partial_year,
    co.country_code,
    co.country_name,
    co.continent,
    co.is_special_partner,
    co.hs_chapter_code,
    co.hs_chapter_label,
    pu.primary_usage_group_code,
    pu.primary_usage_group_label,
    co.import_value_mad,
    co.export_value_mad,
    co.import_weight_kg,
    co.export_weight_kg,
    co.import_value_mad + co.export_value_mad as total_trade_value_mad,
    co.export_value_mad - co.import_value_mad as trade_balance_mad,
    co.import_value_mad / nullif(sum(co.import_value_mad) over (partition by co.year, co.country_code), 0) * 100 as share_of_country_imports_pct,
    co.export_value_mad / nullif(sum(co.export_value_mad) over (partition by co.year, co.country_code), 0) * 100 as share_of_country_exports_pct,
    co.import_value_mad / nullif(sum(co.import_value_mad) over (partition by co.year, co.hs_chapter_code), 0) * 100 as share_of_chapter_imports_pct,
    co.export_value_mad / nullif(sum(co.export_value_mad) over (partition by co.year, co.hs_chapter_code), 0) * 100 as share_of_chapter_exports_pct
from corridors co
left join primary_usage pu
    on co.year = pu.year
   and co.country_code = pu.country_code
   and co.hs_chapter_code = pu.hs_chapter_code
order by co.year, total_trade_value_mad desc
