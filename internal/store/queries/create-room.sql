INSERT INTO rooms (hotel_id, room_type_id, number)
VALUES (@hotel_id, @room_type_id, @number)
RETURNING id, hotel_id, room_type_id, number
