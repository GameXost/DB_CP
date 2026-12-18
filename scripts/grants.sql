\getenv api_password HOTEL_API_PASSWORD

BEGIN;
SELECT 'CREATE ROLE hotel_api' WHERE NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'hotel_api'
) \gexec
ALTER ROLE hotel_api LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS PASSWORD :'api_password';
ALTER ROLE hotel_api IN DATABASE :"DBNAME" SET search_path = public, pg_temp;

REVOKE CREATE ON SCHEMA public FROM PUBLIC, hotel_api;
GRANT USAGE ON SCHEMA public TO hotel_api;
GRANT SELECT ON users, hotels, room_types, rooms,
    services, bookings, booking_rooms, booking_services,
    payments, booking_room_details, service_sales, v_unpaid_bookings, mv_hotel_month_stats TO hotel_api;

REVOKE INSERT, UPDATE, DELETE ON hotels, room_types, services FROM hotel_api;
REVOKE INSERT (name, address), UPDATE (name, address) ON hotels FROM hotel_api;
REVOKE INSERT (hotel_id, name, capacity, base_price), UPDATE (name, capacity, base_price)
    ON room_types FROM hotel_api;
REVOKE INSERT (hotel_id, name, kind, unit_price), UPDATE (name, unit_price) ON services FROM hotel_api;

GRANT DELETE ON users, rooms TO hotel_api;
GRANT INSERT (name, email, phone), UPDATE (name, email, phone) ON users TO hotel_api;
GRANT INSERT (hotel_id, room_type_id, number), UPDATE (number) ON rooms TO hotel_api;
GRANT EXECUTE ON FUNCTION create_booking(uuid, booking_room_input[]),
    transition_booking(uuid, text), transition_stay(uuid, uuid, text) TO hotel_api;
COMMIT;
