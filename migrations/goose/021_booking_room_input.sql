-- +goose Up
CREATE TYPE booking_room_input AS (
    room_id uuid,
    date_from date,
    date_to date,
    services booking_service_input[]
);

-- +goose Down
DROP TYPE booking_room_input;
