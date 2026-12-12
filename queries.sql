CREATE OR REPLACE VIEW v_booking_details AS
SELECT b.id AS booking_id,
       b.status AS booking_status,
       u.name AS guest,
       u.phone,
       h.name AS hotel,
       r.number AS room,
       rt.name AS room_type,
       br.date_from,
       br.date_to,
       br.date_to - br.date_from AS nights,
       p.amount,
       p.status AS payment_status,
       h.id AS hotel_id,
       ROW_NUMBER() OVER (PARTITION BY b.id ORDER BY br.date_from, br.room_id) = 1 AS first_room
FROM bookings b
JOIN users u ON u.id = b.user_id
JOIN booking_rooms br ON br.booking_id = b.id
JOIN rooms r ON r.id = br.room_id
JOIN room_types rt ON rt.id = r.room_type_id
JOIN hotels h ON h.id = r.hotel_id
LEFT JOIN payments p ON p.booking_id = b.id;

CREATE OR REPLACE VIEW v_unpaid_bookings AS
SELECT booking_id,
       guest,
       phone,
       hotel,
       room,
       date_from,
       date_to,
       amount,
       payment_status
FROM v_booking_details
WHERE booking_status = 'pending'
  AND (
      payment_status IS NULL
      OR payment_status IN ('pending', 'failed')
  );

SELECT h.name AS hotel,
       r.number AS room,
       u.name AS guest,
       u.phone,
       u.email,
       br.date_from,
       br.date_to
FROM bookings b
JOIN users u ON u.id = b.user_id
JOIN booking_rooms br ON br.booking_id = b.id
JOIN rooms r ON r.id = br.room_id
JOIN hotels h ON h.id = r.hotel_id
WHERE b.status = 'checked_in'
ORDER BY h.name, r.number;

SELECT u.name AS guest,
       u.phone,
       h.name AS hotel,
       r.number AS room,
       br.date_from,
       br.date_to,
       COALESCE(p.status, 'платежа нет') AS payment_status
FROM bookings b
JOIN users u ON u.id = b.user_id
JOIN booking_rooms br ON br.booking_id = b.id
JOIN rooms r ON r.id = br.room_id
JOIN hotels h ON h.id = r.hotel_id
LEFT JOIN payments p ON p.booking_id = b.id
WHERE br.date_from BETWEEN DATE '2026-12-08' AND DATE '2026-12-14'
  AND b.status = 'pending'
  AND (p.id IS NULL OR p.status IN ('pending', 'failed'))
ORDER BY br.date_from, h.name, r.number;

SELECT hotel,
       COUNT(*) AS payments_count,
       SUM(amount) AS revenue,
       ROUND(AVG(amount)) AS average_payment
FROM v_booking_details
WHERE first_room AND payment_status = 'paid'
GROUP BY hotel_id, hotel
HAVING COUNT(*) >= 2
ORDER BY revenue DESC;

SELECT u.id,
       u.name,
       u.email,
       u.phone
FROM users u
WHERE NOT EXISTS (
    SELECT 1
    FROM bookings b
    WHERE b.user_id = u.id
)
ORDER BY u.name;

SELECT u.name,
       u.email,
       u.phone
FROM users u
WHERE EXISTS (
    SELECT 1
    FROM bookings b
    JOIN booking_rooms br ON br.booking_id = b.id
    LEFT JOIN payments p ON p.booking_id = b.id
    WHERE b.user_id = u.id
      AND b.status = 'pending'
      AND br.date_from > DATE '2026-12-07'
      AND (p.id IS NULL OR p.status IN ('pending', 'failed'))
)
ORDER BY u.name;

WITH paid_services AS (
    SELECT bs.*
    FROM booking_services bs
    JOIN booking_rooms br ON br.id = bs.booking_room_id
    JOIN payments p ON p.booking_id = br.booking_id
    WHERE p.status = 'paid'
)
SELECT h.name AS hotel,
       s.name AS service,
       s.kind,
       COUNT(bs.service_id) AS orders_count,
       COALESCE(SUM(bs.quantity * bs.unit_price), 0) AS revenue
FROM services s
JOIN hotels h ON h.id = s.hotel_id
LEFT JOIN paid_services bs ON bs.service_id = s.id
GROUP BY h.id, h.name, s.id, s.name, s.kind
ORDER BY revenue DESC, h.name;

SELECT u.name AS guest,
       p.amount,
       p.status
FROM payments p
JOIN bookings b ON b.id = p.booking_id
JOIN users u ON u.id = b.user_id
WHERE p.status = 'paid'
  AND p.amount > (
      SELECT AVG(amount)
      FROM payments
      WHERE status = 'paid'
  )
ORDER BY p.amount DESC
LIMIT 10;

WITH room_type_stats AS (
    SELECT h.id AS hotel_id,
           h.name AS hotel,
           rt.name AS room_type,
           COUNT(DISTINCT b.id) AS bookings_count
    FROM hotels h
    JOIN rooms r ON r.hotel_id = h.id
    JOIN room_types rt ON rt.id = r.room_type_id
    LEFT JOIN booking_rooms br ON br.room_id = r.id
    LEFT JOIN bookings b ON b.id = br.booking_id AND b.status <> 'cancelled'
    GROUP BY h.id, h.name, rt.id, rt.name
),
ranked_types AS (
    SELECT hotel,
           room_type,
           bookings_count,
           ROW_NUMBER() OVER (
               PARTITION BY hotel_id
               ORDER BY bookings_count DESC, room_type
           ) AS position
    FROM room_type_stats
)
SELECT hotel,
       room_type,
       bookings_count,
       position
FROM ranked_types
WHERE position <= 2
ORDER BY hotel, position;

WITH monthly_revenue AS (
    SELECT DATE_TRUNC('month', date_from)::date AS month,
           SUM(amount) AS revenue
    FROM v_booking_details
    WHERE first_room AND payment_status = 'paid'
    GROUP BY DATE_TRUNC('month', date_from)
),
revenue_stats AS (
    SELECT month,
           revenue,
           LAG(revenue) OVER (ORDER BY month) AS previous_month,
           SUM(revenue) OVER (ORDER BY month) AS total_revenue
    FROM monthly_revenue
)
SELECT month,
       revenue,
       previous_month,
       total_revenue
FROM revenue_stats
ORDER BY month;

WITH guest_stats AS (
    SELECT u.id,
           u.name,
           COUNT(DISTINCT b.id) AS bookings_count,
           COALESCE(SUM(p.amount), 0) AS total_spent
    FROM users u
    JOIN bookings b ON b.user_id = u.id
    LEFT JOIN payments p
        ON p.booking_id = b.id
       AND p.status = 'paid'
    WHERE b.status <> 'cancelled'
    GROUP BY u.id, u.name
),
guest_rating AS (
    SELECT name,
           bookings_count,
           total_spent,
           RANK() OVER (ORDER BY total_spent DESC) AS position
    FROM guest_stats
)
SELECT name,
       bookings_count,
       total_spent,
       position
FROM guest_rating
ORDER BY position, name
LIMIT 10;

SELECT *
FROM v_booking_details
ORDER BY date_from
LIMIT 10;

SELECT *
FROM v_unpaid_bookings
ORDER BY date_from;

CREATE MATERIALIZED VIEW IF NOT EXISTS mv_hotel_month_stats AS
SELECT hotel_id, hotel,
       DATE_TRUNC('month', date_from)::date AS month,
       COUNT(DISTINCT booking_id) AS bookings_count,
       SUM(nights) AS nights,
       COALESCE(SUM(amount) FILTER (
           WHERE first_room AND payment_status = 'paid'
       ), 0) AS revenue
FROM v_booking_details
WHERE booking_status <> 'cancelled'
GROUP BY hotel_id, hotel, DATE_TRUNC('month', date_from)
WITH NO DATA;

REFRESH MATERIALIZED VIEW mv_hotel_month_stats;

SELECT *
FROM mv_hotel_month_stats
ORDER BY hotel, month;
