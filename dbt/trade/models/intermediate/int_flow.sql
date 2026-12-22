with source_flows as (

    select
        flow_code,
        flow_label,
        min(trade_date) as first_seen_date,
        max(trade_date) as last_seen_date,
        count(*) as source_row_count
    from {{ ref('stg_trade') }}
    where flow_code is not null
    group by
        flow_code,
        flow_label

),

mapped as (

    select
        {{ generate_surrogate_key(['f.flow_code', 'f.flow_label']) }} as flow_key,
        f.flow_code,
        f.flow_label,
        coalesce(m.trade_direction, 'Other') as trade_direction,
        coalesce(m.customs_regime, 'Unmapped') as customs_regime,
        coalesce(m.is_temporary_admission, false) as is_temporary_admission,
        coalesce(m.valuation_basis, 'Unknown') as valuation_basis,
        coalesce(m.is_direct_trade, false) as is_direct_trade,
        m.notes as mapping_notes,
        f.first_seen_date,
        f.last_seen_date,
        f.source_row_count
    from source_flows f
    left join {{ ref('flow_regime_mapping') }} m
        on f.flow_code = m.flow_code

)

select * from mapped
