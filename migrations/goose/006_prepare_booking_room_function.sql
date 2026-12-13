-- +goose Up
-- +goose StatementBegin
CREATE OR REPLACE FUNCTION public.prepare_booking_room() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog, pg_temp AS $$
BEGIN
    PERFORM 1 FROM public.rooms WHERE id = NEW.room_id FOR NO KEY UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Room does not exist' USING ERRCODE = 'HB404';
    END IF;

    IF EXISTS (
        SELECT 1 FROM public.booking_rooms br
        JOIN public.bookings b ON b.id = br.booking_id
        WHERE br.room_id = NEW.room_id
          AND b.status <> 'cancelled'
          AND br.date_from < NEW.date_to AND NEW.date_from < br.date_to
    ) THEN
        RAISE EXCEPTION 'Room is already booked for those dates' USING ERRCODE = 'HB409';
    END IF;

    SELECT rt.base_price INTO STRICT NEW.nightly_price
    FROM public.rooms r JOIN public.room_types rt ON rt.id = r.room_type_id
    WHERE r.id = NEW.room_id;
    RETURN NEW;
END;
$$;
-- +goose StatementEnd

REVOKE ALL ON FUNCTION public.prepare_booking_room() FROM PUBLIC;

-- +goose Down
DROP FUNCTION public.prepare_booking_room();
