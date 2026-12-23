with overview as (
    select
        total_import_value_mad,
        total_export_value_mad,
        total_import_value_mad + total_export_value_mad as total_trade_value_mad
    from {{ ref('mart_trade_overview') }}
),

mart_totals as (
    select 'mart_trade_by_country' as mart_name, sum(import_value_mad) as imp, sum(export_value_mad) as exp
    from {{ ref('mart_trade_by_country') }}
    union all
    select 'mart_trade_by_continent', sum(import_value_mad), sum(export_value_mad)
    from {{ ref('mart_trade_by_continent') }}
    union all
    select 'mart_trade_by_product', sum(import_value_mad), sum(export_value_mad)
    from {{ ref('mart_trade_by_product') }}
    union all
    select 'mart_trade_by_usage_group', sum(import_value_mad), sum(export_value_mad)
    from {{ ref('mart_trade_by_usage_group') }}
    union all
    select 'mart_trade_by_remarkable_product', sum(import_value_mad), sum(export_value_mad)
    from {{ ref('mart_trade_by_remarkable_product') }}
    union all
    select 'mart_trade_corridors', sum(import_value_mad), sum(export_value_mad)
    from {{ ref('mart_trade_corridors') }}
    union all
    select
        'mart_trade_regime_breakdown',
        sum(case when trade_direction = 'Import' then trade_value_mad else 0 end),
        sum(case when trade_direction = 'Export' then trade_value_mad else 0 end)
    from {{ ref('mart_trade_regime_breakdown') }}
)

select
    m.mart_name,
    o.total_import_value_mad as overview_imp,
    m.imp as mart_imp,
    o.total_export_value_mad as overview_exp,
    m.exp as mart_exp
from mart_totals m
cross join overview o
where abs(m.imp - o.total_import_value_mad) / nullif(abs(o.total_import_value_mad), 0) > 1e-9
   or abs(m.exp - o.total_export_value_mad) / nullif(abs(o.total_export_value_mad), 0) > 1e-9
