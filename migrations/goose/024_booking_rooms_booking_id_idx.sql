-- +goose Up
-- на ранних томах такой индекс уже мог быть
-- +goose StatementBegin
DO $$
BEGIN
    IF to_regclass('public.booking_rooms_booking_idx') IS NULL THEN
        CREATE INDEX booking_rooms_booking_id_idx ON public.booking_rooms (booking_id);
    END IF;
END;
$$;
-- +goose StatementEnd

-- +goose Down
DROP INDEX IF EXISTS public.booking_rooms_booking_id_idx;
