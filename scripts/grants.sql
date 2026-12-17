\getenv api_password HOTEL_API_PASSWORD

BEGIN;
SELECT 'CREATE ROLE hotel_api' WHERE NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'hotel_api'
) \gexec
ALTER ROLE hotel_api LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS PASSWORD :'api_password';
ALTER ROLE hotel_api IN DATABASE :"DBNAME" SET search_path = public, pg_temp;

GRANT USAGE ON SCHEMA public TO hotel_api;
GRANT SELECT ON public.users, public.hotels, public.room_types, public.rooms,
    public.services, public.bookings, public.booking_rooms, public.booking_services,
    public.payments, public.booking_room_details, public.service_sales, public.v_unpaid_bookings, public.mv_hotel_month_stats TO hotel_api;

REVOKE INSERT, UPDATE, DELETE ON public.hotels, public.room_types, public.services FROM hotel_api;
REVOKE INSERT (name, address), UPDATE (name, address) ON public.hotels FROM hotel_api;
REVOKE INSERT (hotel_id, name, capacity, base_price), UPDATE (name, capacity, base_price)
    ON public.room_types FROM hotel_api;
REVOKE INSERT (hotel_id, name, kind, unit_price), UPDATE (name, unit_price) ON public.services FROM hotel_api;

GRANT DELETE ON public.users, public.rooms TO hotel_api;
GRANT INSERT (name, email, phone), UPDATE (name, email, phone) ON public.users TO hotel_api;
GRANT INSERT (hotel_id, room_type_id, number), UPDATE (number) ON public.rooms TO hotel_api;
GRANT EXECUTE ON FUNCTION public.create_booking(uuid, public.booking_room_input[]),
    public.transition_booking(uuid, text), public.transition_stay(uuid, uuid, text) TO hotel_api;
COMMIT;
