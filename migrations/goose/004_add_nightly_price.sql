-- +goose Up
ALTER TABLE booking_rooms
    ADD COLUMN nightly_price bigint CHECK (nightly_price > 0);

-- +goose Down
ALTER TABLE booking_rooms DROP COLUMN nightly_price;
