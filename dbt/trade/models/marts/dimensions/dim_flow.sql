{{ config(materialized='table') }}

select
    flow_key,
    flow_code,
    flow_label,
    trade_direction,
    customs_regime,
    is_temporary_admission,
    valuation_basis,
    is_direct_trade,
    mapping_notes,
    first_seen_date,
    last_seen_date,
    source_row_count
from {{ ref('int_flow') }}
order by flow_code
