{{ config(materialized='table') }}

/*
    Period-level data quality and observability summary for monitoring
    completeness, anomalies, and dimension attribute changes.
*/

select
    d.year,
    max(d.reporting_months_in_year) as reporting_months_in_year,
    bool_or(d.is_partial_year) as is_partial_year,

    count(*) as total_rows,
    sum(case when f.is_measures_null then 1 else 0 end) as null_measure_rows,
    sum(case when f.is_zero_weight_and_value then 1 else 0 end) as zero_weight_and_value_rows,
    sum(case when coalesce(f.weight_kg, 0) = 0 and coalesce(f.trade_value_mad, 0) > 0 then 1 else 0 end) as zero_weight_pos_value_rows,
    sum(case when coalesce(f.trade_value_mad, 0) < 0 then 1 else 0 end) as negative_value_rows,
    sum(case when f.has_missing_country then 1 else 0 end) as missing_country_rows,
    sum(case when f.has_missing_product then 1 else 0 end) as missing_product_rows,
    sum(case when c.has_historical_variant then 1 else 0 end) as country_variant_rows,
    sum(case when p.has_historical_variant then 1 else 0 end) as product_variant_rows,

    (sum(case when f.is_measures_null then 1 else 0 end) * 100.0) / nullif(count(*), 0) as null_measure_pct,
    (sum(case when not f.is_measures_null and not f.has_missing_country and not f.has_missing_product then 1 else 0 end) * 100.0)
        / nullif(count(*), 0) as completeness_pct

from {{ ref('fact_trade') }} f
inner join {{ ref('dim_date') }} d on f.date_key = d.date_key
inner join {{ ref('dim_country') }} c on f.country_key = c.country_key
inner join {{ ref('dim_product') }} p on f.product_key = p.product_key
group by d.year
order by d.year
