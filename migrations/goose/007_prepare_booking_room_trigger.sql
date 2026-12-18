-- +goose Up
CREATE OR REPLACE TRIGGER prepare_booking_room BEFORE INSERT ON booking_rooms
FOR EACH ROW EXECUTE FUNCTION prepare_booking_room();

-- +goose Down
DROP TRIGGER prepare_booking_room ON booking_rooms;
