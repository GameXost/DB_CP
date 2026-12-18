-- +goose Up
CREATE INDEX IF NOT EXISTS booking_rooms_booking_idx ON booking_rooms (booking_id);

-- +goose Down
DROP INDEX IF EXISTS booking_rooms_booking_idx;
