{{ config(materialized='table') }}

with base as (

    select
        f.trade_date,
        d.year,
        d.month_number,
        d.is_partial_year,
        f.country_key,
        f.product_key,
        fl.trade_direction,
        fl.is_direct_trade,
        fl.is_temporary_admission,
        f.trade_value_mad,
        f.weight_kg,
        f.supplementary_unit,
        f.is_measures_null,
        f.has_missing_country,
        f.has_missing_product
    from {{ ref('fact_trade') }} f
    inner join {{ ref('dim_date') }} d
        on f.date_key = d.date_key
    inner join {{ ref('dim_flow') }} fl
        on f.flow_key = fl.flow_key

),

bounds as (

    select
        max(year) filter (where not is_partial_year) as latest_full_year,
        max(year) as latest_year,
        max(month_number) filter (where year = (select max(year) from base)) as latest_month_number
    from base

)

select
    min(b.trade_date) as min_trade_date,
    max(b.trade_date) as max_trade_date,
    count(distinct b.trade_date) as total_reporting_months,
    count(distinct b.year) as total_years,
    count(*) as total_fact_rows,
    count(distinct case when b.country_key != -1 then b.country_key end) as distinct_country_versions,
    count(distinct case when b.product_key != -1 then b.product_key end) as distinct_product_versions,

    -- Aggregate totals by direction
    sum(case when b.trade_direction = 'Import' then coalesce(b.trade_value_mad, 0) else 0 end) as total_import_value_mad,
    sum(case when b.trade_direction = 'Export' then coalesce(b.trade_value_mad, 0) else 0 end) as total_export_value_mad,
    sum(case when b.trade_direction = 'Export' then coalesce(b.trade_value_mad, 0) else -coalesce(b.trade_value_mad, 0) end) as total_trade_balance_mad,
    sum(case when b.trade_direction = 'Export' then coalesce(b.trade_value_mad, 0) else 0 end)
        / nullif(sum(case when b.trade_direction = 'Import' then coalesce(b.trade_value_mad, 0) else 0 end), 0) * 100 as total_coverage_ratio_pct,

    sum(case when b.trade_direction = 'Import' then coalesce(b.weight_kg, 0) else 0 end) as total_import_weight_kg,
    sum(case when b.trade_direction = 'Export' then coalesce(b.weight_kg, 0) else 0 end) as total_export_weight_kg,

    -- Aggregate totals for direct movement categories
    sum(case when b.trade_direction = 'Import' and b.is_direct_trade then coalesce(b.trade_value_mad, 0) else 0 end) as direct_import_value_mad,
    sum(case when b.trade_direction = 'Export' and b.is_direct_trade then coalesce(b.trade_value_mad, 0) else 0 end) as direct_export_value_mad,
    sum(case when b.trade_direction = 'Export' and b.is_direct_trade then coalesce(b.trade_value_mad, 0)
             when b.trade_direction = 'Import' and b.is_direct_trade then -coalesce(b.trade_value_mad, 0)
             else 0 end) as direct_trade_balance_mad,

    -- Aggregate totals for temporary processing categories
    sum(case when b.trade_direction = 'Import' and b.is_temporary_admission then coalesce(b.trade_value_mad, 0) else 0 end) as atpa_import_value_mad,
    sum(case when b.trade_direction = 'Export' and b.is_temporary_admission then coalesce(b.trade_value_mad, 0) else 0 end) as atpa_export_value_mad,

    -- Latest complete reporting-period KPIs
    max(bn.latest_full_year) as latest_full_year,
    sum(case when b.year = bn.latest_full_year and b.trade_direction = 'Import' then coalesce(b.trade_value_mad, 0) else 0 end) as latest_full_year_import_mad,
    sum(case when b.year = bn.latest_full_year and b.trade_direction = 'Export' then coalesce(b.trade_value_mad, 0) else 0 end) as latest_full_year_export_mad,
    sum(case when b.year = bn.latest_full_year then
        case when b.trade_direction = 'Export' then coalesce(b.trade_value_mad, 0) else -coalesce(b.trade_value_mad, 0) end
        else 0 end) as latest_full_year_balance_mad,
    sum(case when b.year = bn.latest_full_year and b.trade_direction = 'Export' then coalesce(b.trade_value_mad, 0) else 0 end)
        / nullif(sum(case when b.year = bn.latest_full_year and b.trade_direction = 'Import' then coalesce(b.trade_value_mad, 0) else 0 end), 0) * 100 as latest_full_year_coverage_ratio_pct,

    -- Current partial-period values versus the comparable prior period
    max(bn.latest_year) as latest_ytd_year,
    max(bn.latest_month_number) as latest_ytd_through_month,
    sum(case when b.year = bn.latest_year and b.month_number <= bn.latest_month_number and b.trade_direction = 'Import' then coalesce(b.trade_value_mad, 0) else 0 end) as latest_ytd_import_mad,
    sum(case when b.year = bn.latest_year and b.month_number <= bn.latest_month_number and b.trade_direction = 'Export' then coalesce(b.trade_value_mad, 0) else 0 end) as latest_ytd_export_mad,
    sum(case when b.year = bn.latest_year and b.month_number <= bn.latest_month_number then
        case when b.trade_direction = 'Export' then coalesce(b.trade_value_mad, 0) else -coalesce(b.trade_value_mad, 0) end
        else 0 end) as latest_ytd_balance_mad,
    sum(case when b.year = bn.latest_year - 1 and b.month_number <= bn.latest_month_number and b.trade_direction = 'Import' then coalesce(b.trade_value_mad, 0) else 0 end) as prior_ytd_import_mad,
    sum(case when b.year = bn.latest_year - 1 and b.month_number <= bn.latest_month_number and b.trade_direction = 'Export' then coalesce(b.trade_value_mad, 0) else 0 end) as prior_ytd_export_mad,
    sum(case when b.year = bn.latest_year and b.month_number <= bn.latest_month_number and b.trade_direction = 'Export' then coalesce(b.trade_value_mad, 0) else 0 end)
        / nullif(sum(case when b.year = bn.latest_year and b.month_number <= bn.latest_month_number and b.trade_direction = 'Import' then coalesce(b.trade_value_mad, 0) else 0 end), 0) * 100 as latest_ytd_coverage_ratio_pct,
    (
        sum(case when b.year = bn.latest_year and b.month_number <= bn.latest_month_number and b.trade_direction = 'Import' then coalesce(b.trade_value_mad, 0) else 0 end)
        - sum(case when b.year = bn.latest_year - 1 and b.month_number <= bn.latest_month_number and b.trade_direction = 'Import' then coalesce(b.trade_value_mad, 0) else 0 end)
    ) / nullif(sum(case when b.year = bn.latest_year - 1 and b.month_number <= bn.latest_month_number and b.trade_direction = 'Import' then coalesce(b.trade_value_mad, 0) else 0 end), 0) * 100 as latest_ytd_import_yoy_growth_pct,
    (
        sum(case when b.year = bn.latest_year and b.month_number <= bn.latest_month_number and b.trade_direction = 'Export' then coalesce(b.trade_value_mad, 0) else 0 end)
        - sum(case when b.year = bn.latest_year - 1 and b.month_number <= bn.latest_month_number and b.trade_direction = 'Export' then coalesce(b.trade_value_mad, 0) else 0 end)
    ) / nullif(sum(case when b.year = bn.latest_year - 1 and b.month_number <= bn.latest_month_number and b.trade_direction = 'Export' then coalesce(b.trade_value_mad, 0) else 0 end), 0) * 100 as latest_ytd_export_yoy_growth_pct,

    -- Data quality metrics
    sum(case when b.is_measures_null then 1 else 0 end) as null_measure_rows,
    sum(case when b.has_missing_country then 1 else 0 end) as missing_country_rows,
    sum(case when b.has_missing_product then 1 else 0 end) as missing_product_rows

from base b
cross join bounds bn
