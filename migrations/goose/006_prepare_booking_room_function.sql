-- +goose Up
-- +goose StatementBegin
CREATE OR REPLACE FUNCTION prepare_booking_room() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog, public, pg_temp AS $$
BEGIN
    PERFORM 1 FROM rooms WHERE id = NEW.room_id FOR NO KEY UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Room does not exist' USING ERRCODE = 'HB404';
    END IF;

    IF EXISTS (
        SELECT 1 FROM booking_rooms br
        JOIN bookings b ON b.id = br.booking_id
        WHERE br.room_id = NEW.room_id
          AND b.status <> 'cancelled'
          AND br.date_from < NEW.date_to AND NEW.date_from < br.date_to
    ) THEN
        RAISE EXCEPTION 'Room is already booked for those dates' USING ERRCODE = 'HB409';
    END IF;

    SELECT rt.base_price INTO STRICT NEW.nightly_price
    FROM rooms r JOIN room_types rt ON rt.id = r.room_type_id
    WHERE r.id = NEW.room_id;
    RETURN NEW;
END;
$$;
-- +goose StatementEnd

REVOKE ALL ON FUNCTION prepare_booking_room() FROM PUBLIC;

-- +goose Down
DROP FUNCTION prepare_booking_room();
