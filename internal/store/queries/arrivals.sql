SELECT d.booking_id, b.user_id, d.hotel_id, d.room_id, d.number, d.date_from, d.date_to
FROM booking_room_details d JOIN bookings b ON b.id = d.booking_id
WHERE b.status <> 'cancelled' AND d.date_from >= @date_from AND d.date_from < @date_to
ORDER BY d.date_from, d.hotel_id, d.number, d.id
LIMIT @limit OFFSET @offset
