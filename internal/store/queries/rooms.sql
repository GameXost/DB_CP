SELECT t.id, t.hotel_id, t.room_type_id, t.number
FROM rooms t
WHERE (@hotel_id::uuid IS NULL OR t.hotel_id = @hotel_id)
  AND (@room_type_id::uuid IS NULL OR t.room_type_id = @room_type_id)
ORDER BY %s
LIMIT @limit OFFSET @offset
