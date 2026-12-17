-- срез на 07.12.2026, суммы в копейках
-- 1. заселённые гости
SELECT h.name AS hotel,
       r.number AS room,
       u.name AS guest,
       u.phone,
       u.email,
       br.date_from,
       br.date_to,
       br.checked_in_at
FROM bookings b
JOIN users u ON u.id = b.user_id
JOIN booking_rooms br ON br.booking_id = b.id
JOIN rooms r ON r.id = br.room_id
JOIN hotels h ON h.id = r.hotel_id
WHERE br.status = 'checked_in' AND b.status = 'confirmed'
ORDER BY h.name, r.number;

-- 2. неоплаченные заезды на ближайшую неделю
SELECT guest, phone, hotel, room, date_from, date_to,
       COALESCE(payment_status, 'платежа нет') AS payment_status
FROM v_unpaid_bookings
WHERE date_from BETWEEN DATE '2026-12-08' AND DATE '2026-12-14'
ORDER BY date_from, hotel, room;

-- 3. выручка и средний чек по отелю первого заезда
SELECT hotel,
       COUNT(*) AS payments_count,
       SUM(amount) AS revenue,
       ROUND(AVG(amount)) AS average_payment
FROM v_booking_details
WHERE first_room AND payment_status = 'paid'
GROUP BY hotel_id, hotel
HAVING COUNT(*) >= 2
ORDER BY revenue DESC;

-- 4. гости без броней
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

-- 5. гости с предстоящими неоплаченными заездами
SELECT u.name,
       u.email,
       u.phone
FROM users u
WHERE EXISTS (
    SELECT 1
    FROM v_unpaid_bookings unpaid
    WHERE unpaid.user_id = u.id AND unpaid.date_from > DATE '2026-12-07'
)
ORDER BY u.name;

-- 6. продажи услуг, включая позиции каталога без продаж
SELECT h.name AS hotel,
       s.name AS service,
       s.kind,
       COUNT(bs.service_id) AS orders_count,
       COALESCE(SUM(bs.amount), 0) AS revenue
FROM services s
JOIN hotels h ON h.id = s.hotel_id
LEFT JOIN service_sales bs ON bs.service_id = s.id
GROUP BY h.id, s.id
ORDER BY revenue DESC, h.name;

-- 7. десять самых крупных платежей выше среднего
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

-- 8. два самых популярных типа номеров каждого отеля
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
    GROUP BY h.id, rt.id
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

-- 9. динамика выручки по месяцу первого заезда
WITH monthly_revenue AS (
    SELECT DATE_TRUNC('month', date_from)::date AS month,
           SUM(amount) AS revenue
    FROM v_booking_details
    WHERE first_room AND payment_status = 'paid'
    GROUP BY DATE_TRUNC('month', date_from)
)
SELECT month,
       revenue,
       LAG(revenue) OVER (ORDER BY month) AS previous_month,
       SUM(revenue) OVER (ORDER BY month) AS total_revenue
FROM monthly_revenue
ORDER BY month;

-- 10. рейтинг гостей по сумме оплаченных броней
WITH guest_stats AS (
    SELECT u.name,
           COUNT(*) AS bookings_count,
           COALESCE(SUM(p.amount), 0) AS total_spent
    FROM users u
    JOIN bookings b ON b.user_id = u.id
    LEFT JOIN payments p
        ON p.booking_id = b.id
       AND p.status = 'paid'
    WHERE b.status <> 'cancelled'
    GROUP BY u.id
)
SELECT name,
       bookings_count,
       total_spent,
       RANK() OVER (ORDER BY total_spent DESC) AS position
FROM guest_stats
ORDER BY position, name
LIMIT 10;

SELECT *
FROM v_booking_details
ORDER BY date_from
LIMIT 10;

SELECT *
FROM v_unpaid_bookings
ORDER BY date_from;

REFRESH MATERIALIZED VIEW mv_hotel_month_stats;

SELECT *
FROM mv_hotel_month_stats
ORDER BY hotel, month;
