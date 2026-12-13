SELECT r.id, r.hotel_id, r.room_type_id, r.number, rt.capacity, rt.base_price
FROM rooms r
JOIN room_types rt ON rt.id = r.room_type_id
WHERE (@hotel_id::uuid IS NULL OR r.hotel_id = @hotel_id)
  AND NOT EXISTS (
      SELECT 1
      FROM booking_rooms br
      JOIN bookings b ON b.id = br.booking_id
      WHERE br.room_id = r.id AND b.status <> 'cancelled'
        AND br.date_from < @date_to AND @date_from < br.date_to
  )
ORDER BY r.hotel_id, r.number
LIMIT @limit OFFSET @offset
