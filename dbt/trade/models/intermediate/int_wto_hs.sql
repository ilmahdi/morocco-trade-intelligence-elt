{{ config(materialized='view') }}

/*
    Normalizes the external classification reference and selects the hierarchy
    levels required by the product dimension.
*/

select
    hs_code,
    hs_level,
    case
        when hs_level = 4 then 'Heading'
        when hs_level = 6 then 'Subheading'
    end as hs_level_name,
    wto_sector,
    hs_1992_status,
    hs_1996_status,
    hs_2002_status,
    hs_2007_status,
    hs_2012_status,
    hs_2017_status,
    hs_2022_status,
    hs_2022_status_label,
    description_sc_fr,
    description_st_fr
from {{ ref('stg_wto_hs') }}
where hs_level in (4, 6)
