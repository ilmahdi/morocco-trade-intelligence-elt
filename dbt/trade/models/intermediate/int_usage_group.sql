select
    usage_group_code,
    usage_group_label,
    min(trade_date) as first_seen_date,
    max(trade_date) as last_seen_date,
    count(*) as source_row_count
from {{ ref('stg_trade') }}
where usage_group_code is not null
group by
    usage_group_code,
    usage_group_label
