select
    movement_type_key,
    movement_type,
    direction,
    affects_stock,
    description
from (
    values
        (1, N'RECEIPT', N'Inbound', cast(1 as bit), N'Goods received from supplier or warehouse'),
        (2, N'TRANSFER_IN', N'Inbound', cast(1 as bit), N'Stock transferred in from another store'),
        (3, N'RETURN', N'Inbound', cast(1 as bit), N'Customer return restocked'),
        (4, N'SALE', N'Outbound', cast(1 as bit), N'Stock sold to a customer'),
        (5, N'TRANSFER_OUT', N'Outbound', cast(1 as bit), N'Stock transferred out from another store'),
        (6, N'DAMAGE', N'Outbound', cast(1 as bit), N'Stock written off due to damage'),
        (7, N'LOSS', N'Outbound', cast(1 as bit), N'Stock lost or stolen'),
        (8, N'ADJUSTMENT', N'Adjustment', cast(1 as bit), N'Manual stock-count adjustment'),
        (9, N'Unknown', N'Unknown', cast(0 as bit), N'Placeholder for unrecognised movement types')
) as movement_types (
    movement_type_key,
    movement_type,
    direction,
    affects_stock,
    description
)
