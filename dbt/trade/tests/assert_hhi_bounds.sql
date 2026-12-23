select
    year,
    trade_direction,
    dimension_type,
    hhi,
    hhi_normalized,
    top_1_share_pct,
    top_5_share_pct,
    top_10_share_pct
from {{ ref('mart_trade_concentration') }}
where hhi < 0
   or hhi > 10000.0001
   or hhi_normalized < 0
   or hhi_normalized > 1.000001
   or top_1_share_pct > top_5_share_pct + 0.0001
   or top_5_share_pct > top_10_share_pct + 0.0001
   or top_10_share_pct > 100.0001
