-- The bronze source already contains SCD Type 2 versions, so model that history
-- directly instead of snapshotting it a second time.
with cleaned as (
    select
        nullif(ltrim(rtrim(product_id)), '') as product_id,
        product_name,
        nullif(ltrim(rtrim(pack_size)), '') as pack_size,
        brand,
        category,
        subcategory,
        nullif(ltrim(rtrim(supplier_id)), '') as supplier_id,
        try_convert(decimal(18, 2), nullif(ltrim(rtrim(unit_cost_kes)), '')) as unit_cost_kes,
        try_convert(decimal(18, 2), nullif(ltrim(rtrim(retail_price_kes)), '')) as retail_price_kes,
        try_convert(decimal(9, 2), nullif(ltrim(rtrim(margin_percentage)), '')) as margin_percentage,
        try_convert(date, nullif(ltrim(rtrim(introduction_date)), '')) as introduction_date,
        try_convert(date, nullif(ltrim(rtrim(valid_from)), '')) as valid_from,
        try_convert(date, nullif(ltrim(rtrim(valid_to)), '')) as source_valid_to,
        try_convert(date, nullif(ltrim(rtrim(discontinued_date)), '')) as discontinued_date,
        case
            when upper(ltrim(rtrim(is_active))) in ('TRUE', '1') then cast(1 as bit)
            when upper(ltrim(rtrim(is_active))) in ('FALSE', '0') then cast(0 as bit)
        end as is_active
    from {{ source('bronze', 'products_raw') }}
)
select
    cast(product_id as nvarchar(50)) as product_id,
    cast(product_name as nvarchar(200)) as product_name,
    cast(pack_size as nvarchar(100)) as pack_size,
    cast(brand as nvarchar(100)) as brand,
    cast(category as nvarchar(100)) as category,
    cast(subcategory as nvarchar(100)) as subcategory,
    cast(supplier_id as nvarchar(50)) as supplier_id,
    unit_cost_kes,
    retail_price_kes,
    margin_percentage,
    case
        when margin_percentage < 20 then 'low'
        when margin_percentage <= 40 then 'medium'
        when margin_percentage > 40 then 'high'
    end as margin_band,
    introduction_date,
    valid_from,
    source_valid_to as valid_to,
    discontinued_date,
    is_active,
    case
        when source_valid_to is null then cast(1 as bit)
        else cast(0 as bit)
    end as is_current_version
from cleaned
