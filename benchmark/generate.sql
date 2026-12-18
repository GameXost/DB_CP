\set ON_ERROR_STOP on
BEGIN;
SET LOCAL search_path = public, pg_temp;

-- загружаем историю в отдельную базу до установки триггеров бронирования
DO $$
BEGIN
    IF current_database() !~ '^hotel_bench_[a-f0-9]+$'
       OR to_regclass('goose_db_version') IS NOT NULL THEN
        RAISE EXCEPTION 'нужна временная база из benchmark/run.py до применения Goose';
    END IF;
END;
$$;

CREATE TEMP TABLE stays ON COMMIT DROP AS
WITH inventory AS (
    SELECT row_number() OVER (ORDER BY h.name COLLATE "C", r.number) AS n,
           r.id, t.base_price, s.id AS service_id, s.unit_price
    FROM rooms r
    JOIN hotels h ON h.id = r.hotel_id
    JOIN room_types t ON t.id = r.room_type_id
    JOIN services s ON s.hotel_id = h.id AND s.name = 'Завтрак'
)
SELECT md5('booking-' || i)::uuid AS booking_id,
       md5('stay-' || i)::uuid AS stay_id,
       u.id AS user_id, r.id AS room_id, r.base_price,
       DATE '2026-08-25' - 7 * ((i - 1) / 100) + (i % 3) AS arrival,
       1 + (i + (i - 1) / 100) % 5 AS nights,
       r.service_id, r.unit_price, i % 3 <> 0 AS breakfast,
       i % 11 = 0 AS cancelled
FROM generate_series(1, :'rows'::integer) AS i
JOIN inventory r ON r.n = 1 + (i - 1) % 100
JOIN users u ON u.email = 'user' || (1 + (i - 1) % 299) || '@example.com';

INSERT INTO bookings (id, user_id, created_at, status)
SELECT booking_id, user_id, arrival - 14,
       CASE WHEN cancelled THEN 'cancelled' ELSE 'completed' END
FROM stays;

INSERT INTO booking_rooms (id, booking_id, room_id, date_from, date_to)
SELECT stay_id, booking_id, room_id, arrival, arrival + nights FROM stays;

INSERT INTO booking_services (booking_room_id, service_id, quantity, unit_price)
SELECT stay_id, service_id, nights, unit_price FROM stays WHERE breakfast;

INSERT INTO payments (booking_id, amount, status, paid_at)
SELECT booking_id, nights * (base_price + CASE WHEN breakfast THEN unit_price ELSE 0 END),
       CASE WHEN cancelled THEN 'refunded' ELSE 'paid' END, arrival - 13
FROM stays;

COMMIT;
