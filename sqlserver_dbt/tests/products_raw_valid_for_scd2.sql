select *
from {{ source('bronze', 'products_raw') }}
where nullif(ltrim(rtrim(product_id)), '') is null
   or nullif(ltrim(rtrim(supplier_id)), '') is null
   or try_convert(date, nullif(ltrim(rtrim(valid_from)), '')) is null
   or try_convert(date, nullif(ltrim(rtrim(introduction_date)), '')) is null
   or (
       nullif(ltrim(rtrim(valid_to)), '') is not null
       and try_convert(date, nullif(ltrim(rtrim(valid_to)), '')) is null
   )
   or (
       nullif(ltrim(rtrim(discontinued_date)), '') is not null
       and try_convert(date, nullif(ltrim(rtrim(discontinued_date)), '')) is null
   )
   or try_convert(decimal(18, 2), nullif(ltrim(rtrim(unit_cost_kes)), '')) is null
   or try_convert(decimal(18, 2), nullif(ltrim(rtrim(unit_cost_kes)), '')) <= 0
   or try_convert(decimal(18, 2), nullif(ltrim(rtrim(retail_price_kes)), '')) is null
   or try_convert(decimal(18, 2), nullif(ltrim(rtrim(retail_price_kes)), '')) <= 0
   or try_convert(decimal(9, 2), nullif(ltrim(rtrim(margin_percentage)), '')) is null
   or upper(ltrim(rtrim(is_active))) not in ('TRUE', 'FALSE', '1', '0')
   or nullif(ltrim(rtrim(is_active)), '') is null
   or try_convert(date, nullif(ltrim(rtrim(introduction_date)), ''))
      > try_convert(date, nullif(ltrim(rtrim(valid_from)), ''))
   or (
       nullif(ltrim(rtrim(valid_to)), '') is not null
       and try_convert(date, nullif(ltrim(rtrim(valid_to)), ''))
           < try_convert(date, nullif(ltrim(rtrim(valid_from)), ''))
   )
