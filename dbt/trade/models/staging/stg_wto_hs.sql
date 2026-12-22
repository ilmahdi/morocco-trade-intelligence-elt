{{ config(materialized='view') }}

with source as (

    select *
    from read_parquet('{{ var("silver_wto_hs_path") }}')

)

select
    {{ clean_string('hs_code') }} as hs_code,
    cast(hs_level as integer) as hs_level,
    {{ clean_string('sector') }} as wto_sector,
    {{ clean_string('hs_1992') }} as hs_1992_status,
    {{ clean_string('hs_1996') }} as hs_1996_status,
    {{ clean_string('hs_2002') }} as hs_2002_status,
    {{ clean_string('hs_2007') }} as hs_2007_status,
    {{ clean_string('hs_2012') }} as hs_2012_status,
    {{ clean_string('hs_2017') }} as hs_2017_status,
    {{ clean_string('hs_2022') }} as hs_2022_status,
    {{ clean_string('hs_2022_status_label') }} as hs_2022_status_label,
    {{ clean_string('description_sc_fr') }} as description_sc_fr,
    {{ clean_string('description_st_fr') }} as description_st_fr
from source
