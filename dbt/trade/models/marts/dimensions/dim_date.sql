{{ config(materialized='table') }}

with trade_dates as (

    select distinct
        trade_date
    from {{ ref('stg_trade') }}
    where trade_date is not null

),

bounds as (

    select
        date_trunc('year', min(trade_date))::date as start_date,
        (date_trunc('year', max(trade_date)) + interval '1 year' - interval '1 day')::date as end_date
    from trade_dates

),

year_coverage as (

    select
        extract(year from trade_date)::integer as year_num,
        count(*) as reporting_months_in_year
    from trade_dates
    group by 1

),

calendar as (

    select
        unnest(generate_series(b.start_date, b.end_date, interval '1 day'))::date as full_date
    from bounds b

)

select
    cast(strftime(c.full_date, '%Y%m%d') as integer) as date_key,
    c.full_date as trade_date,
    extract(year from c.full_date)::integer as year,
    extract(quarter from c.full_date)::integer as quarter,
    'Q' || extract(quarter from c.full_date)::varchar as quarter_label,
    extract(year from c.full_date)::varchar || '-Q' || extract(quarter from c.full_date)::varchar as year_quarter,
    extract(month from c.full_date)::integer as month_number,
    strftime(c.full_date, '%B') as month_name,
    strftime(c.full_date, '%b') as month_short_name,
    strftime(c.full_date, '%Y-%m') as year_month,
    (extract(year from c.full_date)::integer * 100 + extract(month from c.full_date)::integer) as year_month_sort,
    extract(day from c.full_date)::integer as day_of_month,
    (c.full_date = last_day(c.full_date)) as is_month_end,
    (extract(month from c.full_date)::integer in (3, 6, 9, 12) and c.full_date = last_day(c.full_date)) as is_quarter_end,
    (extract(month from c.full_date)::integer = 12 and extract(day from c.full_date)::integer = 31) as is_year_end,
    (td.trade_date is not null) as is_trade_reporting_date,
    coalesce(yc.reporting_months_in_year, 0) as reporting_months_in_year,
    (coalesce(yc.reporting_months_in_year, 0) < 12) as is_partial_year

from calendar c
left join trade_dates td
    on c.full_date = td.trade_date
left join year_coverage yc
    on extract(year from c.full_date)::integer = yc.year_num
order by c.full_date
