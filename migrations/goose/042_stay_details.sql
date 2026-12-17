-- +goose Up
CREATE OR REPLACE VIEW public.booking_room_details AS
SELECT br.id, br.booking_id, br.room_id, r.number, r.hotel_id,
       br.date_from, br.date_to, br.nightly_price, r.room_type_id,
       br.status AS stay_status, br.checked_in_at, br.checked_out_at
FROM public.booking_rooms br JOIN public.rooms r ON r.id = br.room_id;

-- платёж учитываем один раз по первому заезду
CREATE OR REPLACE VIEW public.v_booking_details AS
SELECT b.id AS booking_id,
       b.status AS booking_status,
       u.name AS guest,
       u.phone,
       h.name AS hotel,
       br.number AS room,
       rt.name AS room_type,
       br.date_from,
       br.date_to,
       br.date_to - br.date_from AS nights,
       p.amount,
       p.status AS payment_status,
       h.id AS hotel_id,
       ROW_NUMBER() OVER (PARTITION BY b.id ORDER BY br.date_from, br.room_id) = 1 AS first_room,
       b.user_id,
       br.id AS booking_room_id, br.stay_status, br.checked_in_at, br.checked_out_at
FROM bookings b
JOIN users u ON u.id = b.user_id
JOIN public.booking_room_details br ON br.booking_id = b.id
JOIN room_types rt ON rt.id = br.room_type_id
JOIN hotels h ON h.id = br.hotel_id
LEFT JOIN payments p ON p.booking_id = b.id;

-- +goose Down
-- убрать добавленные столбцы можно только пересоздав зависимые отчёты
DROP MATERIALIZED VIEW public.mv_hotel_month_stats;
DROP VIEW public.v_unpaid_bookings;
DROP VIEW public.v_booking_details;
DROP VIEW public.booking_room_details;

CREATE OR REPLACE VIEW public.booking_room_details AS
SELECT br.id, br.booking_id, br.room_id, r.number, r.hotel_id,
       br.date_from, br.date_to, br.nightly_price, r.room_type_id
FROM public.booking_rooms br JOIN public.rooms r ON r.id = br.room_id;

-- платёж учитываем один раз по первому заезду
CREATE OR REPLACE VIEW public.v_booking_details AS
SELECT b.id AS booking_id,
       b.status AS booking_status,
       u.name AS guest,
       u.phone,
       h.name AS hotel,
       br.number AS room,
       rt.name AS room_type,
       br.date_from,
       br.date_to,
       br.date_to - br.date_from AS nights,
       p.amount,
       p.status AS payment_status,
       h.id AS hotel_id,
       ROW_NUMBER() OVER (PARTITION BY b.id ORDER BY br.date_from, br.room_id) = 1 AS first_room,
       b.user_id
FROM bookings b
JOIN users u ON u.id = b.user_id
JOIN public.booking_room_details br ON br.booking_id = b.id
JOIN room_types rt ON rt.id = br.room_type_id
JOIN hotels h ON h.id = br.hotel_id
LEFT JOIN payments p ON p.booking_id = b.id;

CREATE OR REPLACE VIEW public.v_unpaid_bookings AS
SELECT booking_id,
       guest,
       phone,
       hotel,
       room,
       date_from,
       date_to,
       amount,
       payment_status,
       user_id
FROM public.v_booking_details
WHERE booking_status = 'pending'
  AND (
      payment_status IS NULL
      OR payment_status IN ('pending', 'failed')
  );

CREATE MATERIALIZED VIEW public.mv_hotel_month_stats AS
SELECT hotel_id, hotel,
       DATE_TRUNC('month', date_from)::date AS month,
       COUNT(DISTINCT booking_id) AS bookings_count,
       SUM(nights) AS nights,
       COUNT(*) FILTER (WHERE first_room AND payment_status = 'paid') AS paid_count,
       COALESCE(SUM(amount) FILTER (
           WHERE first_room AND payment_status = 'paid'
       ), 0) AS revenue
FROM public.v_booking_details
WHERE booking_status <> 'cancelled'
GROUP BY hotel_id, hotel, DATE_TRUNC('month', date_from);

-- +goose StatementBegin
DO $$
BEGIN
    IF EXISTS (SELECT FROM pg_roles WHERE rolname = 'hotel_api') THEN
        GRANT SELECT ON public.booking_room_details, public.v_unpaid_bookings, public.mv_hotel_month_stats TO hotel_api;
    END IF;
END;
$$;
-- +goose StatementEnd
