WITH monthly AS (
    SELECT month, sum(paid_count) AS booking_count, sum(revenue) AS amount
    FROM mv_hotel_month_stats
    GROUP BY month HAVING sum(paid_count) > 0
), calendar AS (
    SELECT generate_series(min(month)::timestamp, max(month)::timestamp, interval '1 month')::date AS month
    FROM monthly
), filled AS (
    SELECT c.month, coalesce(m.booking_count, 0) AS booking_count, coalesce(m.amount, 0) AS amount
    FROM calendar c LEFT JOIN monthly m USING (month)
)
SELECT month, booking_count, amount, amount - lag(amount) OVER (ORDER BY month) AS amount_change
FROM filled
ORDER BY month
LIMIT @limit OFFSET @offset
