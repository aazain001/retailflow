{{ config(materialized='table') }}

select
    product_id,
    product_name,
    category,
    sub_category,
    list_price
from {{ ref('stg_products') }}
