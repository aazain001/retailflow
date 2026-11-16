{{ config(
    materialized='incremental',
    unique_key='order_id',
    on_schema_change='fail'
) }}

-- Incremental on order_date: only new / late-arriving days are re-processed.
select
    order_id,
    customer_id,
    product_id,
    category,
    order_date,
    sum(quantity) as quantity,
    sum(line_amount) as revenue,
    order_status
from {{ ref('int_order_lines') }}
where order_status in ('completed', 'delivered', 'shipped')

{% if is_incremental() %}
    and order_date >= (select coalesce(max(order_date), '1900-01-01') from {{ this }})
{% endif %}

group by all
