-- +goose Up
CREATE VIEW booking_room_details AS
SELECT br.id, br.booking_id, br.room_id, r.number, r.hotel_id,
       br.date_from, br.date_to, br.nightly_price, r.room_type_id
FROM booking_rooms br JOIN rooms r ON r.id = br.room_id;

-- +goose Down
DROP VIEW booking_room_details;
