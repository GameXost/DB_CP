SELECT booking_id, user_id, amount, min(date_from) AS first_arrival
FROM v_unpaid_bookings
GROUP BY booking_id, user_id, amount
ORDER BY first_arrival NULLS LAST, booking_id
LIMIT @limit OFFSET @offset
