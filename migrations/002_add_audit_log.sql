BEGIN;

CREATE TABLE public.audit_log (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    entity_type text NOT NULL,
    entity_id uuid NOT NULL,
    operation text NOT NULL,
    changed_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    changed_by name NOT NULL DEFAULT session_user,
    old_id uuid,
    new_id uuid,
    old_hotel_id uuid,
    new_hotel_id uuid,
    old_name text,
    new_name text,
    old_price bigint,
    new_price bigint,
    old_capacity integer,
    new_capacity integer,
    old_kind public.service_kind,
    new_kind public.service_kind,
    CONSTRAINT audit_log_operation_check CHECK (operation IN ('INSERT', 'UPDATE', 'DELETE'))
);

CREATE INDEX audit_log_entity_history_idx
    ON public.audit_log (entity_type, entity_id, changed_at DESC);

CREATE FUNCTION public.record_catalog_change()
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

REVOKE ALL ON FUNCTION public.record_catalog_change() FROM PUBLIC;

CREATE TRIGGER audit_room_types
    AFTER INSERT OR UPDATE OR DELETE ON public.room_types
    FOR EACH ROW EXECUTE FUNCTION public.record_catalog_change();

CREATE TRIGGER audit_services
    AFTER INSERT OR UPDATE OR DELETE ON public.services
    FOR EACH ROW EXECUTE FUNCTION public.record_catalog_change();

COMMIT;
