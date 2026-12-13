-- +goose Up
-- +goose StatementBegin
CREATE OR REPLACE FUNCTION public.prepare_booking_service() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog, pg_temp AS $$
DECLARE
    booking_hotel uuid;
    nights integer;
    catalog_service public.services%ROWTYPE;
BEGIN
    SELECT r.hotel_id, br.date_to - br.date_from INTO STRICT booking_hotel, nights
    FROM public.booking_rooms br JOIN public.rooms r ON r.id = br.room_id
    WHERE br.id = NEW.booking_room_id
    FOR NO KEY UPDATE OF br;

    SELECT * INTO catalog_service FROM public.services WHERE id = NEW.service_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Service does not exist' USING ERRCODE = 'HB404';
    END IF;
    IF catalog_service.hotel_id <> booking_hotel THEN
        RAISE EXCEPTION 'Service belongs to a different hotel' USING ERRCODE = 'HB400';
    END IF;

    IF catalog_service.kind = 'meal_plan' THEN
        IF EXISTS (
            SELECT 1 FROM public.booking_services bs
            JOIN public.services s ON s.id = bs.service_id
            WHERE bs.booking_room_id = NEW.booking_room_id AND s.kind = 'meal_plan'
        ) THEN
            RAISE EXCEPTION 'Only one meal plan is allowed per room' USING ERRCODE = 'HB400';
        END IF;
        NEW.quantity := nights;
    ELSIF NEW.quantity IS NULL OR NEW.quantity <= 0 THEN
        RAISE EXCEPTION 'An extra service requires a positive quantity' USING ERRCODE = 'HB400';
    END IF;
    NEW.unit_price := catalog_service.unit_price;
    RETURN NEW;
END;
$$;
-- +goose StatementEnd

REVOKE ALL ON FUNCTION public.prepare_booking_service() FROM PUBLIC;

-- +goose Down
DROP FUNCTION public.prepare_booking_service();
