with overview as (
    select
        total_import_value_mad,
        total_export_value_mad,
        total_trade_balance_mad
    from {{ ref('mart_trade_overview') }}
),
yearly as (
    select
        sum(import_value_mad) as import_value_mad,
        sum(export_value_mad) as export_value_mad,
        sum(trade_balance_mad) as trade_balance_mad
    from {{ ref('mart_trade_yearly') }}
),
monthly as (
    select
        sum(import_value_mad) as import_value_mad,
        sum(export_value_mad) as export_value_mad,
        sum(trade_balance_mad) as trade_balance_mad
    from {{ ref('mart_trade_monthly') }}
)
select
    o.total_import_value_mad as overview_imp,
    y.import_value_mad as yearly_imp,
    m.import_value_mad as monthly_imp
from overview o
cross join yearly y
cross join monthly m
where abs(o.total_import_value_mad - y.import_value_mad) > 2.0
   or abs(o.total_export_value_mad - y.export_value_mad) > 2.0
   or abs(o.total_trade_balance_mad - y.trade_balance_mad) > 2.0
   or abs(o.total_import_value_mad - m.import_value_mad) > 2.0
   or abs(o.total_export_value_mad - m.export_value_mad) > 2.0
   or abs(o.total_trade_balance_mad - m.trade_balance_mad) > 2.0
