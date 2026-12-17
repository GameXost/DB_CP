-- +goose Up
-- +goose StatementBegin
CREATE FUNCTION public.check_booking_hotel() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog, pg_temp AS $$
DECLARE
    booking_ids uuid[];
BEGIN
    IF TG_TABLE_NAME = 'rooms' THEN
        SELECT array_agg(booking_id) INTO booking_ids
        FROM public.booking_rooms WHERE room_id = NEW.id;
    ELSE
        booking_ids := ARRAY[NEW.booking_id];
        IF TG_OP = 'UPDATE' THEN
            PERFORM 1 FROM public.rooms WHERE id = NEW.room_id FOR SHARE;
        END IF;
    END IF;

    -- разные номера могут одновременно добавлять в одну бронь
    PERFORM 1 FROM public.bookings
    WHERE id = ANY(booking_ids) ORDER BY id FOR NO KEY UPDATE;

    IF EXISTS (
        SELECT FROM public.booking_rooms br
        JOIN public.rooms r ON r.id = br.room_id
        WHERE br.booking_id = ANY(booking_ids)
        GROUP BY br.booking_id
        HAVING count(DISTINCT r.hotel_id) > 1
    ) THEN
        RAISE EXCEPTION 'All rooms in a booking must belong to the same hotel' USING ERRCODE = 'HB400';
    END IF;
    RETURN NULL;
END;
$$;
-- +goose StatementEnd

REVOKE ALL ON FUNCTION public.check_booking_hotel() FROM PUBLIC;

-- +goose Down
DROP FUNCTION public.check_booking_hotel();
