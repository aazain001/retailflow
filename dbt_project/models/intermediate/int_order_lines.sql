-- One row per order line, joined to product. This is the grain fact_orders is built from.
select
    o.order_id,
    o.customer_id,
    o.product_id,
    p.category,
    p.sub_category,
    o.order_date,
    o.quantity,
    o.unit_price,
    o.line_amount,
    o.order_status
from {{ ref('stg_orders') }} o
left join {{ ref('stg_products') }} p
    on o.product_id = p.product_id
