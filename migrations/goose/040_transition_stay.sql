-- +goose Up
-- +goose StatementBegin
CREATE FUNCTION public.transition_stay(target_id uuid, stay_id uuid, action text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pg_temp AS $$
DECLARE
    booking_status text;
    stay public.booking_rooms%ROWTYPE;
BEGIN
    -- общий порядок блокировок с возвратом и выездом из последнего номера
    SELECT status INTO booking_status FROM public.bookings WHERE id = target_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Booking does not exist' USING ERRCODE = 'HB404';
    END IF;

    -- без идентификатора можно выбрать только единственное проживание
    BEGIN
        SELECT * INTO STRICT stay FROM public.booking_rooms
        WHERE booking_id = target_id AND (stay_id IS NULL OR id = stay_id)
        FOR UPDATE;
    EXCEPTION
        WHEN no_data_found THEN
            RAISE EXCEPTION 'Stay does not belong to this booking' USING ERRCODE = 'HB404';
        WHEN too_many_rows THEN
            RAISE EXCEPTION 'Specify booking_room_id for this booking' USING ERRCODE = 'HB400';
    END;

    IF booking_status <> 'confirmed' OR NOT EXISTS (
        SELECT FROM public.payments WHERE booking_id = target_id AND status = 'paid'
    ) THEN
        RAISE EXCEPTION 'A paid, confirmed booking is required' USING ERRCODE = 'HB409';
    END IF;

    IF action = 'check-in' AND stay.status = 'not_checked_in' THEN
        -- один номер могут попытаться заселить из разных броней
        PERFORM 1 FROM public.rooms WHERE id = stay.room_id FOR NO KEY UPDATE;
        IF EXISTS (
            SELECT FROM public.booking_rooms
            WHERE room_id = stay.room_id AND status = 'checked_in'
        ) THEN
            RAISE EXCEPTION 'Check out of the previous stay first' USING ERRCODE = 'HB409';
        END IF;
        UPDATE public.booking_rooms SET status = 'checked_in', checked_in_at = clock_timestamp()
        WHERE id = stay.id;
    ELSIF action = 'check-out' AND stay.status = 'checked_in' THEN
        UPDATE public.booking_rooms SET status = 'checked_out', checked_out_at = clock_timestamp()
        WHERE id = stay.id;
        IF NOT EXISTS (
            SELECT FROM public.booking_rooms WHERE booking_id = target_id AND status <> 'checked_out'
        ) THEN
            UPDATE public.bookings SET status = 'completed' WHERE id = target_id;
        END IF;
    ELSE
        RAISE EXCEPTION 'Invalid transition for this stay' USING ERRCODE = 'HB409';
    END IF;
END;
$$;
-- +goose StatementEnd

REVOKE ALL ON FUNCTION public.transition_stay(uuid, uuid, text) FROM PUBLIC;

-- +goose Down
DROP FUNCTION public.transition_stay(uuid, uuid, text);
