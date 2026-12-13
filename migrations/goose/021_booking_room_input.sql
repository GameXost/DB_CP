-- +goose Up
CREATE TYPE public.booking_room_input AS (
    room_id uuid,
    date_from date,
    date_to date,
    services public.booking_service_input[]
);

-- +goose Down
DROP TYPE public.booking_room_input;
