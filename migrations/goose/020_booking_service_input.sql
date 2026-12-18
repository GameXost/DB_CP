-- +goose Up
CREATE TYPE booking_service_input AS (
    service_id uuid,
    quantity integer
);

-- +goose Down
DROP TYPE booking_service_input;
