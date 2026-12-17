-- +goose Up
-- пересечение периодов для одного номера проверяет prepare_booking_room
ALTER TABLE public.booking_rooms DROP CONSTRAINT booking_rooms_room_booking_key;

-- +goose StatementBegin
CREATE OR REPLACE FUNCTION public.create_booking(guest_id uuid, items public.booking_room_input[]) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pg_temp AS $$
DECLARE
    new_booking_id uuid;
    new_room_id uuid;
    item public.booking_room_input;
    room_ids uuid[];
    locked_rooms bigint;
    total bigint;
BEGIN
    IF coalesce(cardinality(items), 0) = 0 THEN
        RAISE EXCEPTION 'At least one room is required' USING ERRCODE = 'HB400';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM public.users WHERE id = guest_id) THEN
        RAISE EXCEPTION 'Guest does not exist' USING ERRCODE = 'HB404';
    END IF;
    -- один и тот же номер на разные периоды блокируем один раз
    SELECT array_agg(DISTINCT i.room_id) INTO room_ids FROM unnest(items) AS i;
    IF array_position(room_ids, NULL) IS NOT NULL THEN
        RAISE EXCEPTION 'Room id is required' USING ERRCODE = 'HB400';
    END IF;
    PERFORM r.id FROM public.rooms r
    WHERE r.id = ANY(room_ids)
    ORDER BY r.id FOR NO KEY UPDATE;
    GET DIAGNOSTICS locked_rooms = ROW_COUNT;
    IF locked_rooms <> cardinality(room_ids) THEN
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

-- +goose Down
ALTER TABLE public.booking_rooms
    ADD CONSTRAINT booking_rooms_room_booking_key UNIQUE (room_id, booking_id);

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
