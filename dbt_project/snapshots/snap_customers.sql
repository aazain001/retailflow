{% snapshot snap_customers %}

{{
    config(
        target_schema='snapshots',
        unique_key='customer_id',
        strategy='check',
        check_cols=['city', 'country'],
    )
}}

-- SCD Type 2: keeps history when a customer moves city/country.
select * from {{ ref('stg_customers') }}

{% endsnapshot %}
