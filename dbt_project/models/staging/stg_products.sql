select
    product_id,
    trim(product_name) as product_name,
    trim(category) as category,
    trim(sub_category) as sub_category,
    cast(list_price as number(18, 2)) as list_price
from {{ source('raw', 'raw_products') }}
where product_id is not null
