select
    gift_card_type_key,
    transaction_type,
    transaction_category,
    description
from (
    values
        (1, N'issue', N'Credit', N'Initial card load at issuance'),
        (2, N'top_up', N'Credit', N'Card reloaded by customer'),
        (3, N'redeem', N'Debit', N'Card used to pay for a purchase'),
        (4, N'refund', N'Credit', N'Refund credited back to the card'),
        (5, N'expiry', N'Debit', N'Unused balance expired'),
        (6, N'adjustment', N'Credit', N'Manual adjustment by operations'),
        (7, N'Unknown', N'Unknown', N'Placeholder for unrecognised types')
) as gift_card_types (
    gift_card_type_key,
    transaction_type,
    transaction_category,
    description
)
