with silver as (
    select count(*) as cnt
    from read_parquet('{{ var("silver_trade_path") }}', hive_partitioning = false, union_by_name = true)
),
fact as (
    select count(*) as cnt
    from {{ ref('fact_trade') }}
)
select
    silver.cnt as silver_rows,
    fact.cnt as fact_rows,
    fact.cnt - silver.cnt as row_diff
from silver
cross join fact
where silver.cnt != fact.cnt
