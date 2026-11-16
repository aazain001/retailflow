-- Custom test: mart revenue must reconcile to staging revenue for completed orders.
-- dbt test convention: this query must return ZERO rows to pass.
select
    'revenue_mismatch' as failure
from (
    select coalesce(sum(line_amount), 0) as staging_revenue
    from {{ ref('stg_orders') }}
    where order_status in ('completed', 'delivered', 'shipped')
) s
join (
    select coalesce(sum(revenue), 0) as mart_revenue
    from {{ ref('fact_orders') }}
) m
    on abs(s.staging_revenue - m.mart_revenue) > 0.01
