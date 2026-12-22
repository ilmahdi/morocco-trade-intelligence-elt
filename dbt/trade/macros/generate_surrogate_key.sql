{% macro generate_surrogate_key(field_list) -%}
    {#
        Deterministic, dependency-free surrogate key.
        Takes the first 13 hex characters (52 bits) of MD5 and casts to BIGINT:
        - Always non-negative (>= 0), reserving -1 for Unknown/Missing members.
        - Safe within IEEE 754 exact integer precision (2^53) and Int64.
    #}
    {%- set fields = [] -%}
    {%- for field in field_list -%}
        {%- do fields.append("coalesce(cast(" ~ field ~ " as varchar), '__NULL__')") -%}
    {%- endfor -%}
    cast('0x' || left(md5(concat_ws('||', {{ fields | join(', ') }})), 13) as bigint)
{%- endmacro %}
