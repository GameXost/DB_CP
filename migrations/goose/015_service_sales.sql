-- +goose Up
CREATE OR REPLACE VIEW service_sales AS
SELECT bs.service_id, s.name, s.hotel_id, br.date_from, bs.quantity,
       bs.unit_price::numeric * bs.quantity AS amount
FROM booking_services bs
JOIN services s ON s.id = bs.service_id
JOIN booking_rooms br ON br.id = bs.booking_room_id
JOIN payments p ON p.booking_id = br.booking_id
WHERE p.status = 'paid';

-- +goose Down
DROP VIEW service_sales;
