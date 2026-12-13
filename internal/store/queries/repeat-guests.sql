SELECT u.id AS user_id, u.name, count(*) AS booking_count
FROM users u JOIN bookings b ON b.user_id = u.id
JOIN payments p ON p.booking_id = b.id
WHERE p.status = 'paid'
GROUP BY u.id
HAVING count(*) >= 2
ORDER BY booking_count DESC, u.id
LIMIT @limit OFFSET @offset
