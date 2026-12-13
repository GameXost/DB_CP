-- +goose Up
ALTER TABLE public.booking_rooms
    ADD COLUMN nightly_price bigint CHECK (nightly_price > 0);

-- +goose Down
ALTER TABLE public.booking_rooms DROP COLUMN nightly_price;
