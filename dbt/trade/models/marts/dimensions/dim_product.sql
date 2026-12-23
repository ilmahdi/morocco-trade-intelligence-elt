{{ config(materialized='table') }}

with wto_headings as (

    select
        hs_code,
        wto_sector,
        hs_2022_status,
        hs_2022_status_label,
        description_sc_fr,
        description_st_fr
    from {{ ref('int_wto_hs') }}
    where hs_level = 4

),

wto_subheadings as (

    select
        hs_code,
        wto_sector,
        hs_2022_status,
        hs_2022_status_label,
        description_sc_fr,
        description_st_fr
    from {{ ref('int_wto_hs') }}
    where hs_level = 6

),

known_products as (

    select
        p.product_key,
        p.hs_product_code,
        p.hs_product_label,
        p.current_hs_product_label,

        p.hs_chapter_code,
        p.hs_chapter_label,

        -- Heading-level classification enrichment
        left(p.hs_product_code, 4) as hs_heading_code,
        coalesce(h.description_sc_fr, 'NON RÉPERTORIÉ (OMC)') as hs_heading_label,
        coalesce(h.description_st_fr, 'NON RÉPERTORIÉ (OMC)') as hs_heading_standard_label,
        coalesce(h.hs_2022_status, '-') as hs_heading_status_2022,
        coalesce(h.hs_2022_status_label, 'Not in WTO HS2022') as hs_heading_status_2022_label,
        (h.hs_code is not null) as is_wto_heading_matched,

        -- Subheading-level classification enrichment
        left(p.hs_product_code, 6) as hs_subheading_code,
        coalesce(s.description_sc_fr, 'NON RÉPERTORIÉ (OMC)') as hs_subheading_label,
        coalesce(s.description_st_fr, 'NON RÉPERTORIÉ (OMC)') as hs_subheading_standard_label,
        coalesce(s.hs_2022_status, '-') as hs_subheading_status_2022,
        coalesce(s.hs_2022_status_label, 'Not in WTO HS2022') as hs_subheading_status_2022_label,
        (s.hs_code is not null) as is_wto_subheading_matched,

        -- Sector classification enrichment
        coalesce(s.wto_sector, h.wto_sector, 'Unknown') as wto_sector,

        p.usage_group_code,
        p.usage_group_label,
        p.remarkable_product_code,
        p.remarkable_product_label,
        p.current_remarkable_product_label,
        p.ctci_section_code,
        p.ctci_section_label,
        p.ctci_division_code,
        p.ctci_division_label,
        p.ctci_group_code,
        p.ctci_group_label,
        p.current_ctci_section_code,
        p.current_ctci_section_label,
        p.current_ctci_division_code,
        p.current_ctci_division_label,
        p.current_ctci_group_code,
        p.current_ctci_group_label,
        p.is_current,
        p.has_historical_variant,
        p.product_version_number,
        false as is_unknown,
        p.first_seen_date,
        p.last_seen_date,
        p.source_row_count
    from {{ ref('int_product') }} p
    left join wto_headings h
        on left(p.hs_product_code, 4) = h.hs_code
    left join wto_subheadings s
        on left(p.hs_product_code, 6) = s.hs_code

),

unknown_member as (

    select
        cast(-1 as bigint) as product_key,
        'UNKNOWN' as hs_product_code,
        'PRODUIT NON RENSEIGNÉ' as hs_product_label,
        'PRODUIT NON RENSEIGNÉ' as current_hs_product_label,
        'UNKNOWN' as hs_chapter_code,
        'INCONNU' as hs_chapter_label,
        'UNKNOWN' as hs_heading_code,
        'INCONNU' as hs_heading_label,
        'INCONNU' as hs_heading_standard_label,
        '-' as hs_heading_status_2022,
        'Unknown' as hs_heading_status_2022_label,
        false as is_wto_heading_matched,
        'UNKNOWN' as hs_subheading_code,
        'INCONNU' as hs_subheading_label,
        'INCONNU' as hs_subheading_standard_label,
        '-' as hs_subheading_status_2022,
        'Unknown' as hs_subheading_status_2022_label,
        false as is_wto_subheading_matched,
        'Unknown' as wto_sector,
        'UNKNOWN' as usage_group_code,
        'INCONNU' as usage_group_label,
        'UNKNOWN' as remarkable_product_code,
        'INCONNU' as remarkable_product_label,
        'INCONNU' as current_remarkable_product_label,
        'UNKNOWN' as ctci_section_code,
        'INCONNU' as ctci_section_label,
        'UNKNOWN' as ctci_division_code,
        'INCONNU' as ctci_division_label,
        'UNKNOWN' as ctci_group_code,
        'INCONNU' as ctci_group_label,
        'UNKNOWN' as current_ctci_section_code,
        'INCONNU' as current_ctci_section_label,
        'UNKNOWN' as current_ctci_division_code,
        'INCONNU' as current_ctci_division_label,
        'UNKNOWN' as current_ctci_group_code,
        'INCONNU' as current_ctci_group_label,
        true as is_current,
        false as has_historical_variant,
        1 as product_version_number,
        true as is_unknown,
        cast(null as date) as first_seen_date,
        cast(null as date) as last_seen_date,
        cast(0 as bigint) as source_row_count

)

select * from unknown_member
union all
select * from known_products
order by hs_product_code, product_version_number
