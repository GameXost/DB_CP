-- +goose Up
CREATE TYPE public.booking_service_input AS (
    service_id uuid,
    quantity integer
);

-- +goose Down
DROP TYPE public.booking_service_input;
