{{ config(materialized='table') }}

with by_product_year as (

    select
        d.year,
        max(d.is_partial_year::integer) = 1 as is_partial_year,
        p.hs_product_code,
        p.current_hs_product_label as hs_product_label,
        p.hs_chapter_code,
        p.hs_chapter_label,
        p.hs_heading_code,
        p.hs_heading_label,
        p.hs_subheading_code,
        p.hs_subheading_label,
        p.wto_sector,
        p.usage_group_code,
        p.usage_group_label,
        p.remarkable_product_code,
        p.current_remarkable_product_label as remarkable_product_label,
        p.current_ctci_section_code as ctci_section_code,
        p.current_ctci_section_label as ctci_section_label,

        sum(case when fl.trade_direction = 'Import' then coalesce(f.trade_value_mad, 0) else 0 end) as import_value_mad,
        sum(case when fl.trade_direction = 'Export' then coalesce(f.trade_value_mad, 0) else 0 end) as export_value_mad,
        sum(case when fl.trade_direction = 'Import' then coalesce(f.weight_kg, 0) else 0 end) as import_weight_kg,
        sum(case when fl.trade_direction = 'Export' then coalesce(f.weight_kg, 0) else 0 end) as export_weight_kg,
        sum(case when fl.trade_direction = 'Import' then coalesce(f.supplementary_unit, 0) else 0 end) as import_supp_unit,
        sum(case when fl.trade_direction = 'Export' then coalesce(f.supplementary_unit, 0) else 0 end) as export_supp_unit

    from {{ ref('fact_trade') }} f
    inner join {{ ref('dim_date') }} d
        on f.date_key = d.date_key
    inner join {{ ref('dim_product') }} p
        on f.product_key = p.product_key
    inner join {{ ref('dim_flow') }} fl
        on f.flow_key = fl.flow_key
    group by
        d.year, p.hs_product_code, p.current_hs_product_label,
        p.hs_chapter_code, p.hs_chapter_label,
        p.hs_heading_code, p.hs_heading_label,
        p.hs_subheading_code, p.hs_subheading_label,
        p.wto_sector,
        p.usage_group_code, p.usage_group_label,
        p.remarkable_product_code, p.current_remarkable_product_label,
        p.current_ctci_section_code, p.current_ctci_section_label

),

ranked as (

    select
        *,
        import_value_mad + export_value_mad as total_trade_value_mad,
        export_value_mad - import_value_mad as trade_balance_mad,
        import_value_mad / nullif(import_weight_kg, 0) as avg_import_unit_value_mad_per_kg,
        export_value_mad / nullif(export_weight_kg, 0) as avg_export_unit_value_mad_per_kg,
        import_value_mad / nullif(sum(import_value_mad) over (partition by year), 0) * 100 as import_share_pct,
        export_value_mad / nullif(sum(export_value_mad) over (partition by year), 0) * 100 as export_share_pct,
        rank() over (partition by year order by import_value_mad desc) as import_rank,
        rank() over (partition by year order by export_value_mad desc) as export_rank,
        rank() over (partition by year order by (import_value_mad + export_value_mad) desc) as total_trade_rank
    from by_product_year

)

select
    *,
    case
        when is_partial_year then null
        else (import_value_mad - lag(import_value_mad) over (partition by hs_product_code order by year))
            / nullif(lag(import_value_mad) over (partition by hs_product_code order by year), 0) * 100
    end as import_yoy_growth_pct,
    case
        when is_partial_year then null
        else (export_value_mad - lag(export_value_mad) over (partition by hs_product_code order by year))
            / nullif(lag(export_value_mad) over (partition by hs_product_code order by year), 0) * 100
    end as export_yoy_growth_pct
from ranked
order by year, hs_product_code
