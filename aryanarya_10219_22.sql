/* 
QUESTION 1: Count of purchases per month (excluding refunded purchases)
Assumptions:
- A refunded purchase means refund_item is NOT NULL.
- We only want to count genuine successful purchases.
- Grouping should be done by month based on purchase_time.
*/
SELECT 
    CONVERT(char(7), purchase_time, 126) AS transaction_month,   -- Format: YYYY-MM
    COUNT(*) AS total_purchases
FROM transactions
WHERE refund_item IS NULL  -- only keep non-refunded orders
GROUP BY CONVERT(char(7), purchase_time, 126)
ORDER BY transaction_month;



/* 
QUESTION 2: Stores with 5+ orders in October 2020
Assumptions:
- Every transaction counts, refund or not.
- We’re only looking at activity inside October 2020.
- A store is considered “active” if it hit at least 5 sales that month.
*/
SELECT 
    COUNT(*) AS active_stores
FROM (
    SELECT 
        store_id
    FROM transactions
    WHERE purchase_time >= '2020-10-01'
      AND purchase_time <  '2020-11-01'
    GROUP BY store_id
    HAVING COUNT(*) >= 5  -- only stores with 5+ orders make it
) AS active_store_list;



/* 
QUESTION 3: Minimum refund time per store (in minutes)
Assumptions:
- refund_item holds the timestamp when the refund was processed.
- Only rows with an actual refund should be considered.
- Refund time = difference between purchase_time and refund_item.
*/
SELECT 
    store_id,
    MIN(DATEDIFF(MINUTE, purchase_time, refund_item)) AS fastest_refund_min
FROM transactions
WHERE refund_item IS NOT NULL
GROUP BY store_id;



/*
QUESTION 4: First order value per store
Assumptions:
- "First order" means the earliest purchase_time recorded for that store.
- If a store has multiple transactions, we want the one that happened first.
*/
WITH first_orders AS (
    SELECT 
        store_id,
        gross_transaction_value AS initial_order_value,
        ROW_NUMBER() OVER (
            PARTITION BY store_id 
            ORDER BY purchase_time ASC
        ) AS rn  -- earliest purchase becomes rn = 1
    FROM transactions
)
SELECT 
    store_id,
    initial_order_value
FROM first_orders
WHERE rn = 1
ORDER BY store_id;



/*
QUESTION 5: Most popular item in first purchases
Assumptions:
- For every buyer, their "first purchase" means the one with the earliest timestamp.
- Popularity = how many buyers picked that item as their first purchase.
- Return only the single most popular item.
*/
WITH initial_buyer_purchases AS (
    SELECT 
        buyer_id,
        item_id,
        store_id,
        ROW_NUMBER() OVER (
            PARTITION BY buyer_id 
            ORDER BY purchase_time ASC
        ) AS rn  -- rn = 1 → buyer’s first purchase
    FROM transactions
)
SELECT TOP 1
    i.item_name,
    COUNT(ibp.buyer_id) AS total_first_buyers
FROM initial_buyer_purchases ibp
JOIN items i
    ON ibp.item_id = i.item_id
   AND ibp.store_id = i.store_id
WHERE ibp.rn = 1
GROUP BY i.item_name
ORDER BY total_first_buyers DESC, i.item_name;  -- break ties deterministically



/* 
QUESTION 6: Refund eligibility flag (within 72 hours)
Assumptions:
- A refund is considered valid only if done within 72 hours of purchase.
- If no refund was made, label it clearly as "No Refund".
*/
SELECT 
    buyer_id,
    purchase_time,
    refund_item,
    store_id,
    item_id,
    gross_transaction_value,
    CASE 
        WHEN refund_item IS NOT NULL
             AND DATEDIFF(HOUR, purchase_time, refund_item) <= 72
            THEN 'Eligible'    -- refund happened on time
        WHEN refund_item IS NOT NULL
             AND DATEDIFF(HOUR, purchase_time, refund_item) > 72
            THEN 'Ineligible'  -- refund was too late
        ELSE 'No Refund'        -- nothing was refunded at all
    END AS refund_status
FROM transactions;



/*
QUESTION 7: Second purchase per buyer
Assumptions:
- A buyer may have multiple purchases; we want the second one chronologically.
- Ignore refunds — just purely transaction order.
*/
WITH purchase_sequence AS (
    SELECT 
        *,
        ROW_NUMBER() OVER (
            PARTITION BY buyer_id 
            ORDER BY purchase_time ASC
        ) AS purchase_number  -- 1 = first, 2 = second, etc.
    FROM transactions
)
SELECT 
    buyer_id,
    purchase_time,
    refund_item,
    store_id,
    item_id,
    gross_transaction_value
FROM purchase_sequence
WHERE purchase_number = 2
ORDER BY buyer_id;



/*
QUESTION 8: Second transaction time per buyer
Assumptions:
- Same logic as Question 7, but this time we only want the timestamp.
- We're ranking transactions (earliest → latest) for each buyer.
*/
WITH transaction_order AS (
    SELECT 
        buyer_id,
        purchase_time,
        ROW_NUMBER() OVER (
            PARTITION BY buyer_id 
            ORDER BY purchase_time
        ) AS transaction_position
)
SELECT 
    buyer_id,
    purchase_time AS second_transaction_time
FROM transaction_order
WHERE transaction_position = 2
ORDER BY buyer_id;
