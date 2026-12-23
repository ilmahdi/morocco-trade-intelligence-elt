select
    flow_code,
    flow_label,
    trade_direction,
    customs_regime
from {{ ref('dim_flow') }}
where customs_regime = 'Unmapped'
   or trade_direction not in ('Import', 'Export')
