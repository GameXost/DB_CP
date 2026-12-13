SELECT t.id, t.hotel_id, t.name, t.capacity, t.base_price
FROM room_types t
WHERE (@search::text IS NULL OR strpos(lower(t.name), lower(@search)) > 0)
  AND (@hotel_id::uuid IS NULL OR t.hotel_id = @hotel_id)
ORDER BY %s
LIMIT @limit OFFSET @offset
