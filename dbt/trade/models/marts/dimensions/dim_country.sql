{{ config(materialized='table') }}

with known_countries as (

    select
        country_key,
        country_code,
        country_name,
        continent,
        current_continent,
        is_current,
        has_historical_variant,
        country_version_number,
        is_special_partner,
        false as is_unknown,
        first_seen_date,
        last_seen_date,
        source_row_count
    from {{ ref('int_country') }}

),

unknown_member as (

    select
        cast(-1 as bigint) as country_key,
        'UNKNOWN' as country_code,
        'INCONNU / NON RENSEIGNÉ' as country_name,
        'UNKNOWN' as continent,
        'UNKNOWN' as current_continent,
        true as is_current,
        false as has_historical_variant,
        1 as country_version_number,
        true as is_special_partner,
        true as is_unknown,
        cast(null as date) as first_seen_date,
        cast(null as date) as last_seen_date,
        cast(0 as bigint) as source_row_count

)

select * from unknown_member
union all
select * from known_countries
order by country_code, country_version_number
