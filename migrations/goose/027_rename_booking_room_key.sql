-- +goose Up
-- +goose StatementBegin
DO $$
BEGIN
    IF EXISTS (
        SELECT FROM pg_constraint
        WHERE conrelid = 'booking_rooms'::regclass AND conname = 'aaa'
    ) THEN
        ALTER TABLE booking_rooms RENAME CONSTRAINT aaa TO booking_rooms_room_booking_key;
    END IF;
END;
$$;
-- +goose StatementEnd

-- +goose Down
ALTER TABLE booking_rooms RENAME CONSTRAINT booking_rooms_room_booking_key TO aaa;
