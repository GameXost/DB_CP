-- +goose Up
DROP FUNCTION IF EXISTS public.create_booking(uuid, jsonb);

-- +goose StatementBegin
CREATE OR REPLACE FUNCTION public.create_booking(guest_id uuid, items public.booking_room_input[]) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pg_temp AS $$
DECLARE
    new_booking_id uuid;
    new_room_id uuid;
    item public.booking_room_input;
    locked_rooms bigint;
    total bigint;
BEGIN
    IF coalesce(cardinality(items), 0) = 0 THEN
        RAISE EXCEPTION 'At least one room is required' USING ERRCODE = 'HB400';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM public.users WHERE id = guest_id) THEN
        RAISE EXCEPTION 'Guest does not exist' USING ERRCODE = 'HB404';
    END IF;
    IF EXISTS (
        SELECT 1 FROM unnest(items) AS i
        GROUP BY i.room_id HAVING count(*) > 1 OR i.room_id IS NULL
    ) THEN
        RAISE EXCEPTION 'Each room must appear exactly once' USING ERRCODE = 'HB400';
    END IF;

    PERFORM r.id FROM public.rooms r
    JOIN unnest(items) AS i ON i.room_id = r.id
    ORDER BY r.id FOR NO KEY UPDATE OF r;
    GET DIAGNOSTICS locked_rooms = ROW_COUNT;
    IF locked_rooms <> cardinality(items) THEN
        RAISE EXCEPTION 'Room does not exist' USING ERRCODE = 'HB404';
    END IF;

    INSERT INTO public.bookings (user_id, status) VALUES (guest_id, 'pending')
    RETURNING id INTO new_booking_id;

    FOREACH item IN ARRAY items LOOP
        INSERT INTO public.booking_rooms (booking_id, room_id, date_from, date_to)
        VALUES (new_booking_id, item.room_id, item.date_from, item.date_to)
        RETURNING id INTO new_room_id;

        INSERT INTO public.booking_services (booking_room_id, service_id, quantity)
        SELECT new_room_id, s.service_id, s.quantity
        FROM unnest(item.services) AS s;
    END LOOP;

    SELECT sum(br.nightly_price::numeric * (br.date_to - br.date_from))
         + coalesce((SELECT sum(bs.unit_price::numeric * bs.quantity)
                     FROM public.booking_services bs
                     JOIN public.booking_rooms sold ON sold.id = bs.booking_room_id
                     WHERE sold.booking_id = new_booking_id), 0)
    INTO total FROM public.booking_rooms br WHERE br.booking_id = new_booking_id;

    INSERT INTO public.payments (booking_id, amount, status)
    VALUES (new_booking_id, total, 'pending');
    RETURN new_booking_id;
END;
$$;
-- +goose StatementEnd

REVOKE ALL ON FUNCTION public.create_booking(uuid, public.booking_room_input[]) FROM PUBLIC;

-- +goose Down
DROP FUNCTION public.create_booking(uuid, public.booking_room_input[]);
