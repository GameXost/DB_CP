-- +goose Up
-- платёж учитываем один раз по первому заезду
CREATE OR REPLACE VIEW public.v_booking_details AS
SELECT b.id AS booking_id,
       b.status AS booking_status,
       u.name AS guest,
       u.phone,
       h.name AS hotel,
       br.number AS room,
       rt.name AS room_type,
       br.date_from,
       br.date_to,
       br.date_to - br.date_from AS nights,
       p.amount,
       p.status AS payment_status,
       h.id AS hotel_id,
       ROW_NUMBER() OVER (PARTITION BY b.id ORDER BY br.date_from, br.room_id) = 1 AS first_room,
       b.user_id
FROM bookings b
JOIN users u ON u.id = b.user_id
JOIN public.booking_room_details br ON br.booking_id = b.id
JOIN room_types rt ON rt.id = br.room_type_id
JOIN hotels h ON h.id = br.hotel_id
LEFT JOIN payments p ON p.booking_id = b.id;

-- +goose Down
DROP VIEW public.v_booking_details;
