-- Staging: clean types, standard names, dedupe. No business logic here.
with source as (
    select * from {{ source('raw', 'raw_orders') }}
),

deduped as (
    select
        *,
        row_number() over (
            partition by order_id, product_id
            order by _loaded_at desc
        ) as _rn
    from source
)

select
    order_id,
    customer_id,
    product_id,
    cast(order_date as date) as order_date,
    cast(quantity as integer) as quantity,
    cast(unit_price as number(18, 2)) as unit_price,
    quantity * unit_price as line_amount,
    lower(trim(order_status)) as order_status
from deduped
where _rn = 1
  and quantity > 0
  and unit_price >= 0
