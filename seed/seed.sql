BEGIN;

INSERT INTO hotels (name, address) VALUES
('Отель «Балтика»', 'Калининград, ул. Ленина, 10'),
('Отель «Невский»', 'Санкт-Петербург, Невский проспект, 25'),
('Отель «Золотое кольцо»', 'Суздаль, ул. Кремлёвская, 5'),
('Отель «Волга»', 'Нижний Новгород, ул. Мира, 15'),
('Отель «Урал»', 'Екатеринбург, ул. Гагарина, 20');

INSERT INTO users (name, email, phone)
SELECT
    (ARRAY[
        'Иванов Иван', 'Петрова Мария', 'Сидоров Алексей',
        'Смирнова Анна', 'Кузнецов Дмитрий', 'Попова Елена',
        'Васильев Сергей', 'Соколова Ольга', 'Михайлов Андрей',
        'Новикова Наталья', 'Фёдоров Максим', 'Морозова Татьяна',
        'Волков Артём', 'Алексеева Ирина', 'Лебедев Илья',
        'Семёнова Юлия', 'Егоров Кирилл', 'Павлова Екатерина',
        'Козлов Михаил', 'Орлова Светлана'
    ])[1 + (i % 20)],
    'user' || i || '@example.com',
    '+7900' || LPAD(i::text, 7, '0')
FROM generate_series(1, 300) AS i;

INSERT INTO room_types (hotel_id, name, capacity, base_price)
SELECT h.id, t.name, t.capacity, t.price * 100
FROM hotels h
CROSS JOIN (VALUES
    ('Стандарт', 2, 4500),
    ('Комфорт', 2, 6500),
    ('Семейный', 4, 9000),
    ('Люкс', 3, 15000)
) AS t(name, capacity, price);

INSERT INTO rooms (hotel_id, room_type_id, number)
SELECT
    h.id,
    rt.id,
    100 + r
FROM hotels h
CROSS JOIN generate_series(1, 20) AS r
JOIN room_types rt
    ON rt.hotel_id = h.id
   AND rt.name = CASE
       WHEN r <= 8 THEN 'Стандарт'
       WHEN r <= 14 THEN 'Комфорт'
       WHEN r <= 18 THEN 'Семейный'
       ELSE 'Люкс'
   END;

INSERT INTO services (hotel_id, name, kind, unit_price)
SELECT h.id, s.name, s.kind::service_kind, s.price * 100
FROM hotels h
CROSS JOIN (VALUES
    ('Без питания', 'meal_plan', 0),
    ('Завтрак', 'meal_plan', 700),
    ('Полупансион', 'meal_plan', 1800),
    ('Парковка (за сутки)', 'extra', 500),
    ('Трансфер из аэропорта', 'extra', 2500),
    ('SPA-пакет', 'extra', 3500)
) AS s(name, kind, price);

-- срез на 07.12.2026
-- последнего гостя оставляем без броней для запроса с not exists
CREATE TEMP TABLE seed_bookings ON COMMIT DROP AS
SELECT i, gen_random_uuid() AS booking_id, u.id AS user_id, r.id AS room_id,
       DATE '2026-10-15' + ((i - 1) / 100) * 10 AS date_from,
       1 + i % 5 AS nights
FROM generate_series(1, 2000) AS i
JOIN users u ON u.email = 'user' || (1 + (i - 1) % 299) || '@example.com'
JOIN (
    SELECT rooms.id, ROW_NUMBER() OVER (ORDER BY h.name, rooms.number) AS n
    FROM rooms JOIN hotels h ON h.id = rooms.hotel_id
) r ON r.n = 1 + (i - 1) % 100;

INSERT INTO bookings (id, user_id, created_at, status)
SELECT booking_id, user_id, LEAST(date_from - 14, DATE '2026-12-06'),
       CASE
           WHEN i % 10 = 0 THEN 'cancelled'
           WHEN date_from + nights <= DATE '2026-12-07' THEN 'completed'
           WHEN date_from <= DATE '2026-12-07' THEN 'checked_in'
           WHEN i % 2 = 1 THEN 'pending'
           ELSE 'confirmed'
       END
FROM seed_bookings;

INSERT INTO booking_rooms (booking_id, room_id, date_from, date_to)
SELECT booking_id, room_id, date_from, date_from + nights
FROM seed_bookings;

INSERT INTO booking_services (booking_room_id, service_id, quantity, unit_price)
SELECT
    br.id,
    s.id,
    br.date_to - br.date_from,
    s.unit_price
FROM booking_rooms br
JOIN seed_bookings sb ON sb.booking_id = br.booking_id
JOIN bookings b ON b.id = br.booking_id
JOIN rooms r ON r.id = br.room_id
JOIN services s
    ON s.hotel_id = r.hotel_id
   AND s.name = 'Завтрак'
WHERE b.status <> 'cancelled'
  AND sb.i % 2 = 0;

INSERT INTO booking_services (booking_room_id, service_id, quantity, unit_price)
SELECT
    br.id,
    s.id,
    br.date_to - br.date_from,
    s.unit_price
FROM booking_rooms br
JOIN seed_bookings sb ON sb.booking_id = br.booking_id
JOIN bookings b ON b.id = br.booking_id
JOIN rooms r ON r.id = br.room_id
JOIN services s
    ON s.hotel_id = r.hotel_id
   AND s.name = 'Парковка (за сутки)'
WHERE b.status <> 'cancelled'
  AND sb.i % 3 = 0;

-- услуги считаем отдельно, чтобы не умножить цену ночи на их количество
WITH extras AS (
    SELECT booking_room_id, SUM(quantity * unit_price) AS amount
    FROM booking_services
    GROUP BY booking_room_id
), totals AS (
    SELECT br.booking_id,
           SUM((br.date_to - br.date_from) * rt.base_price + COALESCE(e.amount, 0)) AS amount
    FROM booking_rooms br
    JOIN rooms r ON r.id = br.room_id
    JOIN room_types rt ON rt.id = r.room_type_id
    LEFT JOIN extras e ON e.booking_room_id = br.id
    GROUP BY br.booking_id
), payment_data AS (
    SELECT b.id, b.created_at, t.amount,
           CASE
               WHEN b.status IN ('confirmed', 'checked_in', 'completed') THEN 'paid'
               WHEN b.status = 'pending' AND sb.i % 20 = 1 THEN 'failed'
               WHEN b.status = 'cancelled' THEN 'refunded'
               ELSE 'pending'
           END AS status
    FROM seed_bookings sb
    JOIN bookings b ON b.id = sb.booking_id
    JOIN totals t ON t.booking_id = b.id
)
INSERT INTO payments (booking_id, amount, status, paid_at)
SELECT id, amount, status,
       CASE WHEN status IN ('paid', 'refunded') THEN created_at + interval '1 day' END
FROM payment_data;

COMMIT;

ANALYZE;
