{{ config(materialized='table') }}

with monthly_balance as (

    select
        date_key,
        trade_date,
        year,
        quarter,
        quarter_label,
        month_number,
        month_name,
        year_month,
        year_month_sort,
        is_partial_year,

        import_value_mad,
        export_value_mad,
        trade_balance_mad,
        coverage_ratio_pct,

        direct_import_value_mad,
        direct_export_value_mad,
        direct_trade_balance_mad,
        direct_export_value_mad / nullif(direct_import_value_mad, 0) * 100 as direct_coverage_ratio_pct,

        atpa_import_value_mad,
        atpa_export_value_mad,
        atpa_trade_balance_mad,
        atpa_export_value_mad / nullif(atpa_import_value_mad, 0) * 100 as atpa_coverage_ratio_pct,

        ytd_import_value_mad,
        ytd_export_value_mad,
        ytd_trade_balance_mad

    from {{ ref('mart_trade_monthly') }}

)

select
    *,
    sum(import_value_mad) over (order by trade_date rows between 11 preceding and current row) as rolling_12m_import_mad,
    sum(export_value_mad) over (order by trade_date rows between 11 preceding and current row) as rolling_12m_export_mad,
    sum(trade_balance_mad) over (order by trade_date rows between 11 preceding and current row) as rolling_12m_balance_mad,
    sum(export_value_mad) over (order by trade_date rows between 11 preceding and current row)
        / nullif(sum(import_value_mad) over (order by trade_date rows between 11 preceding and current row), 0) * 100 as rolling_12m_coverage_ratio_pct
from monthly_balance
order by trade_date
