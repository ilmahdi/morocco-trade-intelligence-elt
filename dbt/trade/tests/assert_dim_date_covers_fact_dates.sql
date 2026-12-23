select distinct
    f.trade_date
from {{ ref('fact_trade') }} f
left join {{ ref('dim_date') }} d
    on f.date_key = d.date_key
where d.date_key is null
   or d.is_trade_reporting_date is not true
