with silver as (
    select
        sum(weight_kg) as total_weight_kg,
        sum(trade_value_mad) as total_value_mad,
        sum(supplementary_unit) as total_supp_unit
    from read_parquet('{{ var("silver_trade_path") }}', hive_partitioning = false, union_by_name = true)
),
fact as (
    select
        sum(weight_kg) as total_weight_kg,
        sum(trade_value_mad) as total_value_mad,
        sum(supplementary_unit) as total_supp_unit
    from {{ ref('fact_trade') }}
)
select
    silver.total_weight_kg as silver_weight,
    fact.total_weight_kg as fact_weight,
    silver.total_value_mad as silver_value,
    fact.total_value_mad as fact_value,
    silver.total_supp_unit as silver_supp,
    fact.total_supp_unit as fact_supp
from silver
cross join fact
where abs(fact.total_weight_kg - silver.total_weight_kg) / nullif(abs(silver.total_weight_kg), 0) > 1e-9
   or abs(fact.total_value_mad - silver.total_value_mad) / nullif(abs(silver.total_value_mad), 0) > 1e-9
   or abs(fact.total_supp_unit - silver.total_supp_unit) / nullif(abs(silver.total_supp_unit), 0) > 1e-9
