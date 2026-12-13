-- +goose Up
-- +goose StatementBegin
DO $upgrade$
BEGIN
    -- на новой базе журнал уже в нужном формате
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'audit_log' AND column_name = 'old_data'
    ) THEN
        RETURN;
    END IF;

    -- ждём завершения записей через старые триггеры
    LOCK TABLE public.room_types, public.services IN SHARE ROW EXCLUSIVE MODE;

    ALTER TABLE public.audit_log
        ADD COLUMN old_id uuid,
        ADD COLUMN new_id uuid,
        ADD COLUMN old_hotel_id uuid,
        ADD COLUMN new_hotel_id uuid,
        ADD COLUMN old_name text,
        ADD COLUMN new_name text,
        ADD COLUMN old_price bigint,
        ADD COLUMN new_price bigint,
        ADD COLUMN old_capacity integer,
        ADD COLUMN new_capacity integer,
        ADD COLUMN old_kind public.service_kind,
        ADD COLUMN new_kind public.service_kind;

    UPDATE public.audit_log
    SET old_id = (old_data ->> 'id')::uuid,
        new_id = (new_data ->> 'id')::uuid,
        old_hotel_id = (old_data ->> 'hotel_id')::uuid,
        new_hotel_id = (new_data ->> 'hotel_id')::uuid,
        old_name = old_data ->> 'name',
        new_name = new_data ->> 'name',
        old_price = COALESCE(old_data ->> 'base_price', old_data ->> 'unit_price')::bigint,
        new_price = COALESCE(new_data ->> 'base_price', new_data ->> 'unit_price')::bigint,
        old_capacity = (old_data ->> 'capacity')::integer,
        new_capacity = (new_data ->> 'capacity')::integer,
        old_kind = (old_data ->> 'kind')::public.service_kind,
        new_kind = (new_data ->> 'kind')::public.service_kind;

    ALTER TABLE public.audit_log DROP COLUMN old_data, DROP COLUMN new_data;

    CREATE OR REPLACE FUNCTION public.record_catalog_change()
    RETURNS trigger
    LANGUAGE plpgsql
    SECURITY DEFINER
    SET search_path = pg_catalog, pg_temp
    AS $$
    BEGIN
        IF TG_OP = 'UPDATE' AND OLD IS NOT DISTINCT FROM NEW THEN
            RETURN NULL;
        END IF;

        IF TG_TABLE_NAME = 'room_types' THEN
            INSERT INTO public.audit_log (
                entity_type, entity_id, operation, old_id, new_id, old_hotel_id, new_hotel_id,
                old_name, new_name, old_price, new_price, old_capacity, new_capacity
            ) VALUES (
                TG_TABLE_NAME, COALESCE(NEW.id, OLD.id), TG_OP, OLD.id, NEW.id, OLD.hotel_id, NEW.hotel_id,
                OLD.name, NEW.name, OLD.base_price, NEW.base_price, OLD.capacity, NEW.capacity
            );
        ELSE
            INSERT INTO public.audit_log (
                entity_type, entity_id, operation, old_id, new_id, old_hotel_id, new_hotel_id,
                old_name, new_name, old_price, new_price, old_kind, new_kind
            ) VALUES (
                TG_TABLE_NAME, COALESCE(NEW.id, OLD.id), TG_OP, OLD.id, NEW.id, OLD.hotel_id, NEW.hotel_id,
                OLD.name, NEW.name, OLD.unit_price, NEW.unit_price, OLD.kind, NEW.kind
            );
        END IF;
        RETURN NULL;
    END;
    $$;
END;
$upgrade$;
-- +goose StatementEnd

-- +goose Down
-- при откате сохраняем историю изменений
SELECT 1;
