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
SELECT h.id, t.name, t.capacity, t.price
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
SELECT h.id, s.name, s.kind::public.service_kind, s.price
FROM hotels h
CROSS JOIN (VALUES
    ('Без питания', 'meal_plan', 0),
    ('Завтрак', 'meal_plan', 700),
    ('Полупансион', 'meal_plan', 1800),
    ('Парковка (за сутки)', 'extra', 500),
    ('Трансфер из аэропорта', 'extra', 2500),
    ('SPA-пакет', 'extra', 3500)
) AS s(name, kind, price);

INSERT INTO bookings (user_id, status)
SELECT
    1 + ((i - 1) % 300),
    CASE
        WHEN (i - 1) / 100 < 5
            THEN CASE WHEN i % 10 = 0
                      THEN 'cancelled'
                      ELSE 'completed'
                 END
        WHEN (i - 1) / 100 = 5
            THEN CASE WHEN i % 5 IN (3, 4)
                      THEN 'checked_in'
                      ELSE 'completed'
                 END
        ELSE
            CASE
                WHEN i % 10 = 0 THEN 'cancelled'
                WHEN i % 10 = 1 THEN 'pending'
                ELSE 'confirmed'
            END
    END
FROM generate_series(1, 2000) AS i;

INSERT INTO booking_rooms (booking_id, room_id, date_from, date_to)
SELECT
    b.id,
    r.id,
    DATE '2026-10-15' + ((b.n - 1) / 100) * 10,
    DATE '2026-10-15' + ((b.n - 1) / 100) * 10 + (1 + b.n % 5)
FROM (
    SELECT id, ROW_NUMBER() OVER (ORDER BY id) AS n
    FROM bookings
) b
JOIN (
    SELECT id, ROW_NUMBER() OVER (ORDER BY id) AS n
    FROM rooms
) r ON r.n = ((b.n - 1) % 100) + 1;

INSERT INTO booking_services (booking_room_id, service_id, quantity, unit_price)
SELECT
    br.id,
    s.id,
    br.date_to - br.date_from,
    s.unit_price
FROM booking_rooms br
JOIN bookings b ON b.id = br.booking_id
JOIN rooms r ON r.id = br.room_id
JOIN services s
    ON s.hotel_id = r.hotel_id
   AND s.name = 'Завтрак'
WHERE b.status <> 'cancelled'
  AND br.id % 2 = 0;


INSERT INTO booking_services (booking_room_id, service_id, quantity, unit_price)
SELECT
    br.id,
    s.id,
    br.date_to - br.date_from,
    s.unit_price
FROM booking_rooms br
JOIN bookings b ON b.id = br.booking_id
JOIN rooms r ON r.id = br.room_id
JOIN services s
    ON s.hotel_id = r.hotel_id
   AND s.name = 'Парковка (за сутки)'
WHERE b.status <> 'cancelled'
  AND br.id % 3 = 0;

INSERT INTO payments (booking_id, amount, status)
SELECT
    b.id,
    (br.date_to - br.date_from) * rt.base_price,
    CASE
        WHEN b.status IN ('completed', 'checked_in')
            THEN 'paid'
        WHEN b.status = 'confirmed' AND b.n % 2 = 0
            THEN 'paid'
        WHEN b.status = 'confirmed'
            THEN 'pending'
        WHEN b.status = 'pending' AND b.n % 2 = 0
            THEN 'failed'
        WHEN b.status = 'pending'
            THEN 'pending'
        WHEN b.status = 'cancelled' AND b.n % 2 = 0
            THEN 'refunded'
        ELSE 'failed'
    END
FROM (
    SELECT id, status, ROW_NUMBER() OVER (ORDER BY id) AS n
    FROM bookings
) b
JOIN booking_rooms br ON br.booking_id = b.id
JOIN rooms r ON r.id = br.room_id
JOIN room_types rt ON rt.id = r.room_type_id
WHERE NOT (b.status = 'pending' AND b.n % 20 = 1);


COMMIT;

ANALYZE;