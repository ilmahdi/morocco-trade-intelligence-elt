with versions as (

    select
        remarkable_product_code,
        remarkable_product_label,
        min(trade_date) as first_seen_date,
        max(trade_date) as last_seen_date,
        count(*) as source_row_count
    from {{ ref('stg_trade') }}
    where remarkable_product_code is not null
    group by
        remarkable_product_code,
        remarkable_product_label

)

select
    remarkable_product_code,
    remarkable_product_label,
    first_value(remarkable_product_label) over (
        partition by remarkable_product_code
        order by last_seen_date desc, source_row_count desc, remarkable_product_label asc
    ) as current_remarkable_product_label,
    count(*) over (partition by remarkable_product_code) > 1 as has_historical_variant,
    first_seen_date,
    last_seen_date,
    source_row_count
from versions
