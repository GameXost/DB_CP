-- +goose Up
CREATE INDEX IF NOT EXISTS booking_rooms_arrival_idx ON booking_rooms (date_from);

-- +goose Down
DROP INDEX IF EXISTS booking_rooms_arrival_idx;
