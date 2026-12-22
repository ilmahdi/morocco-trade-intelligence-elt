with product_versions as (

    select
        hs_product_code,
        hs_product_label,
        hs_chapter_code,
        hs_chapter_label,
        usage_group_code,
        usage_group_label,
        remarkable_product_code,
        remarkable_product_label,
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
    where hs_product_code is not null
    group by
        hs_product_code,
        hs_product_label,
        hs_chapter_code,
        hs_chapter_label,
        usage_group_code,
        usage_group_label,
        remarkable_product_code,
        remarkable_product_label,
        ctci_section_code,
        ctci_section_label,
        ctci_division_code,
        ctci_division_label,
        ctci_group_code,
        ctci_group_label

),

remarkable_current as (

    select distinct
        remarkable_product_code,
        current_remarkable_product_label
    from {{ ref('int_remarkable_product') }}

),

enriched as (

    select
        {{ generate_surrogate_key([
            'p.hs_product_code', 'p.hs_product_label',
            'p.hs_chapter_code', 'p.hs_chapter_label',
            'p.usage_group_code', 'p.usage_group_label',
            'p.remarkable_product_code', 'p.remarkable_product_label',
            'p.ctci_section_code', 'p.ctci_section_label',
            'p.ctci_division_code', 'p.ctci_division_label',
            'p.ctci_group_code', 'p.ctci_group_label'
        ]) }} as product_key,

        p.hs_product_code,
        p.hs_product_label,
        first_value(p.hs_product_label) over (
            partition by p.hs_product_code
            order by p.last_seen_date desc, p.source_row_count desc, p.hs_product_label asc
        ) as current_hs_product_label,

        p.hs_chapter_code,
        p.hs_chapter_label,

        p.usage_group_code,
        p.usage_group_label,

        p.remarkable_product_code,
        p.remarkable_product_label,
        coalesce(rc.current_remarkable_product_label, p.remarkable_product_label) as current_remarkable_product_label,

        p.ctci_section_code,
        p.ctci_section_label,
        p.ctci_division_code,
        p.ctci_division_label,
        p.ctci_group_code,
        p.ctci_group_label,

        first_value(p.ctci_section_code) over (
            partition by p.hs_product_code
            order by p.last_seen_date desc, p.source_row_count desc, p.ctci_section_code asc
        ) as current_ctci_section_code,
        first_value(p.ctci_section_label) over (
            partition by p.hs_product_code
            order by p.last_seen_date desc, p.source_row_count desc, p.ctci_section_label asc
        ) as current_ctci_section_label,
        first_value(p.ctci_division_code) over (
            partition by p.hs_product_code
            order by p.last_seen_date desc, p.source_row_count desc, p.ctci_division_code asc
        ) as current_ctci_division_code,
        first_value(p.ctci_division_label) over (
            partition by p.hs_product_code
            order by p.last_seen_date desc, p.source_row_count desc, p.ctci_division_label asc
        ) as current_ctci_division_label,
        first_value(p.ctci_group_code) over (
            partition by p.hs_product_code
            order by p.last_seen_date desc, p.source_row_count desc, p.ctci_group_code asc
        ) as current_ctci_group_code,
        first_value(p.ctci_group_label) over (
            partition by p.hs_product_code
            order by p.last_seen_date desc, p.source_row_count desc, p.ctci_group_label asc
        ) as current_ctci_group_label,

        row_number() over (
            partition by p.hs_product_code
            order by p.last_seen_date desc, p.source_row_count desc, p.hs_product_label asc
        ) = 1 as is_current,
        count(*) over (partition by p.hs_product_code) > 1 as has_historical_variant,
        row_number() over (
            partition by p.hs_product_code
            order by p.first_seen_date asc, p.last_seen_date asc, p.hs_product_label asc
        ) as product_version_number,

        p.first_seen_date,
        p.last_seen_date,
        p.source_row_count

    from product_versions p
    left join remarkable_current rc
        on p.remarkable_product_code = rc.remarkable_product_code

)

select * from enriched
