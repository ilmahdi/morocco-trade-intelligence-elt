with versions as (

    select
        ctci_section_code,
        ctci_section_label,
        ctci_division_code,
        ctci_division_label,
        ctci_group_code,
        ctci_group_label,
        min(trade_date) as first_seen_date,
        max(trade_date) as last_seen_date,
        count(*) as source_row_count
    from {{ ref('stg_trade') }}
    where ctci_group_code is not null
    group by
        ctci_section_code,
        ctci_section_label,
        ctci_division_code,
        ctci_division_label,
        ctci_group_code,
        ctci_group_label

)

select
    {{ generate_surrogate_key([
        'ctci_section_code', 'ctci_section_label',
        'ctci_division_code', 'ctci_division_label',
        'ctci_group_code', 'ctci_group_label'
    ]) }} as ctci_key,
    ctci_section_code,
    ctci_section_label,
    ctci_division_code,
    ctci_division_label,
    ctci_group_code,
    ctci_group_label,
    (ctci_division_label is null or ctci_group_label is null) as has_missing_label,
    first_seen_date,
    last_seen_date,
    source_row_count
from versions
