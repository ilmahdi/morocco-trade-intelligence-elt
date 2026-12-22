with country_versions as (

    select
        country_code,
        country_name,
        continent,
        min(trade_date) as first_seen_date,
        max(trade_date) as last_seen_date,
        count(*) as source_row_count
    from {{ ref('stg_trade') }}
    where country_code is not null
    group by
        country_code,
        country_name,
        continent

),

ranked as (

    select
        {{ generate_surrogate_key(['country_code', 'country_name', 'continent']) }} as country_key,
        country_code,
        country_name,
        continent,
        first_value(continent) over (
            partition by country_code
            order by last_seen_date desc, source_row_count desc, continent asc
        ) as current_continent,
        row_number() over (
            partition by country_code
            order by last_seen_date desc, source_row_count desc, continent asc
        ) = 1 as is_current,
        count(*) over (partition by country_code) > 1 as has_historical_variant,
        row_number() over (
            partition by country_code
            order by first_seen_date asc, last_seen_date asc, continent asc
        ) as country_version_number,
        country_code in ('AV', 'AP') as is_special_partner,
        first_seen_date,
        last_seen_date,
        source_row_count
    from country_versions

)

select * from ranked
