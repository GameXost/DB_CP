-- +goose Up
CREATE TRIGGER check_booking_hotel
AFTER INSERT OR UPDATE OF booking_id, room_id ON booking_rooms
FOR EACH ROW EXECUTE FUNCTION check_booking_hotel();

-- +goose Down
DROP TRIGGER check_booking_hotel ON booking_rooms;
