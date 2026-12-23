select
    trade_date,
    hs_product_code,
    country_code,
    flow_code,
    count(*) as row_count
from {{ ref('fact_trade') }}
group by 1, 2, 3, 4
having count(*) > 1
