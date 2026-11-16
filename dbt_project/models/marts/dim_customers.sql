{{ config(materialized='table') }}

select
    c.customer_id,
    c.customer_name,
    c.email,
    c.city,
    c.country,
    c.signup_date,
    count(distinct o.order_id) as total_orders,
    coalesce(sum(o.line_amount), 0) as lifetime_revenue,
    min(o.order_date) as first_order_date,
    max(o.order_date) as last_order_date
from {{ ref('stg_customers') }} c
left join {{ ref('stg_orders') }} o
    on c.customer_id = o.customer_id
    and o.order_status in ('completed', 'delivered', 'shipped')
group by all
