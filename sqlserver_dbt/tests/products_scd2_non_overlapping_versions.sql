with sequenced as (
    select
        product_id,
        valid_from,
        valid_to,
        lead(valid_from) over (
            partition by product_id
            order by valid_from
        ) as next_valid_from
    from {{ ref('products_scd2') }}
)
select
    product_id,
    valid_from,
    valid_to,
    next_valid_from
from sequenced
where next_valid_from is not null
  and (valid_to is null or valid_to >= next_valid_from)
