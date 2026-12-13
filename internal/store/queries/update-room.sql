UPDATE rooms
SET number = @number
WHERE id = @id
RETURNING id, hotel_id, room_type_id, number
