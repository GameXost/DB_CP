BEGIN;

SELECT setseed(0.42);

INSERT INTO hotels (name, address)
SELECT 'Отель «' || (ARRAY['Балтика', 'Невский', 'Золотое кольцо', 'Волга', 'Урал',
                           'Кавказ', 'Сибирь', 'Байкал', 'Арбат', 'Заря'])[(i - 1) % 10 + 1] || '»'
           || CASE WHEN i > 10 THEN ' ' || ((i - 1) / 10 + 1) ELSE '' END,
       'г. ' || (ARRAY['Калининград', 'Санкт-Петербург', 'Суздаль', 'Нижний Новгород', 'Екатеринбург',
                       'Сочи', 'Новосибирск', 'Иркутск', 'Москва', 'Казань'])[(i - 1) % 10 + 1]
           || ', ул. ' || (ARRAY['Ленина', 'Мира', 'Советская', 'Гагарина', 'Пушкина'])[1 + floor(random() * 5)::int]
           || ', ' || (1 + floor(random() * 100)::int)
FROM generate_series(1, 5) AS i;

INSERT INTO users (name, email, phone)
SELECT (ARRAY['Иванов Иван', 'Петрова Мария', 'Сидоров Алексей', 'Смирнова Анна', 'Кузнецов Дмитрий',
              'Попова Елена', 'Васильев Сергей', 'Соколова Ольга', 'Михайлов Андрей', 'Новикова Наталья',
              'Фёдоров Максим', 'Морозова Татьяна', 'Волков Артём', 'Алексеева Ирина', 'Лебедев Илья',
              'Семёнова Юлия', 'Егоров Кирилл', 'Павлова Екатерина', 'Козлов Михаил', 'Орлова Светлана'])
           [1 + floor(random() * 20)::int],
       CASE WHEN i % 7 = 0 THEN NULL ELSE 'user' || i || '@example.com' END,
       CASE WHEN i % 11 = 0 AND i % 7 <> 0 THEN NULL ELSE '+7900' || lpad(i::text, 7, '0') END
FROM generate_series(1, 300) AS i;                  

INSERT INTO services (hotel_id, name, kind, unit_price)
SELECT h.id, s.name, s.kind::public.service_kind, s.price
FROM hotels h
CROSS JOIN (VALUES ('Без питания', 'meal_plan', 0),
                   ('Завтрак', 'meal_plan', 700),
                   ('Полупансион', 'meal_plan', 1800),
                   ('Парковка (за сутки)', 'extra', 500),
                   ('Трансфер из аэропорта', 'extra', 2500),
                   ('SPA-пакет', 'extra', 3500)) AS s(name, kind, price);

INSERT INTO room_types (hotel_id, name, capacity, base_price)
SELECT h.id, t.name, t.capacity, round((t.price * (0.8 + random() * 0.4))::numeric, -2)
FROM hotels h
CROSS JOIN (VALUES ('Стандарт', 2, 4500), ('Комфорт', 2, 6500),
                   ('Семейный', 4, 9000), ('Люкс', 3, 15000)) AS t(name, capacity, price);

INSERT INTO rooms (hotel_id, room_type_id, number)
SELECT h.id, rt.id, ((r - 1) / 10 + 1) * 100 + (r - 1) % 10 + 1
FROM hotels h
CROSS JOIN generate_series(1, 20) AS r 
JOIN room_types rt ON rt.hotel_id = h.id
 AND rt.name = CASE WHEN (r - 1) % 10 < 5 THEN 'Стандарт'
                    WHEN (r - 1) % 10 < 8 THEN 'Комфорт'
                    WHEN (r - 1) % 10 = 8 THEN 'Семейный'
                    ELSE 'Люкс' END;

INSERT INTO bookings (user_id, status)
SELECT u.id, 'pending'
FROM (SELECT 1 + floor(random() * (SELECT count(*) FROM users))::int AS user_n
      FROM generate_series(1, 2000)) s 
JOIN (SELECT id, row_number() OVER (ORDER BY id)::int AS n FROM users) u ON u.n = s.user_n;

INSERT INTO booking_rooms (booking_id, room_id, date_from, date_to)
SELECT b.id,
       r.id,
       p.start_date + ((b.n - 1) / p.room_cnt) * 7,
       p.start_date + ((b.n - 1) / p.room_cnt) * 7 + (1 + b.n % 7)
FROM (SELECT id, row_number() OVER (ORDER BY id)::int AS n FROM bookings) b
CROSS JOIN (SELECT (SELECT count(*) FROM rooms)::int AS room_cnt,
                   DATE '2026-12-01' - ((SELECT count(*) FROM bookings) / (SELECT count(*) FROM rooms) * 7 * 7 / 10)::int AS start_date) p
JOIN (SELECT id, row_number() OVER (ORDER BY id)::int AS n FROM rooms) r ON r.n = (b.n - 1) % p.room_cnt + 1;

UPDATE bookings b
SET status = CASE
        WHEN t.date_to <= DATE '2026-12-01' THEN CASE WHEN t.roll < 0.9 THEN 'completed' ELSE 'cancelled' END
        WHEN t.date_from <= DATE '2026-12-01' THEN 'checked_in'
        WHEN t.roll < 0.75 THEN 'confirmed'
        WHEN t.roll < 0.9 THEN 'pending'
        ELSE 'cancelled'
    END
FROM (SELECT booking_id, date_from, date_to, random() AS roll FROM booking_rooms) t
WHERE t.booking_id = b.id;

INSERT INTO rooms (hotel_id, room_type_id, number)
SELECT rt.hotel_id, rt.id, 999
FROM room_types rt
WHERE rt.name = 'Люкс'
ORDER BY rt.id
LIMIT 1;

INSERT INTO users (name, email, phone) VALUES ('Кузьмин Дмитрий', 'dmitry.kuzmin@example.com', '+79001230003');

INSERT INTO bookings (id, user_id, status)
SELECT v.id::uuid, (SELECT id FROM users WHERE email = 'user1@example.com'), v.status
FROM (VALUES ('00000000-0000-0000-0000-000000000001', 'completed'),
             ('00000000-0000-0000-0000-000000000002', 'completed'),
             ('00000000-0000-0000-0000-000000000003', 'completed'),
             ('00000000-0000-0000-0000-000000000004', 'confirmed'),
             ('00000000-0000-0000-0000-000000000005', 'cancelled'),
             ('00000000-0000-0000-0000-000000000006', 'confirmed'),
             ('00000000-0000-0000-0000-000000000007', 'confirmed'),
             ('00000000-0000-0000-0000-000000000008', 'pending')
     ) AS v(id, status);

INSERT INTO booking_rooms (booking_id, room_id, date_from, date_to)
SELECT v.booking_id::uuid, (SELECT id FROM rooms WHERE number = 999), v.date_from::date, v.date_to::date
FROM (VALUES ('00000000-0000-0000-0000-000000000001', '2026-10-10', '2026-10-11'),
             ('00000000-0000-0000-0000-000000000002', '2026-10-11', '2026-10-14'),
             ('00000000-0000-0000-0000-000000000003', '2026-10-14', '2026-11-28'),
             ('00000000-0000-0000-0000-000000000004', '2026-12-30', '2027-01-03'),
             ('00000000-0000-0000-0000-000000000005', '2027-02-01', '2027-02-04'),
             ('00000000-0000-0000-0000-000000000006', '2027-02-01', '2027-02-04'),
             ('00000000-0000-0000-0000-000000000007', '2027-03-10', '2027-03-11'),
             ('00000000-0000-0000-0000-000000000008', '2027-04-01', '2027-04-03')
     ) AS v(booking_id, date_from, date_to);

INSERT INTO booking_services (booking_room_id, service_id, quantity, unit_price)
SELECT br.id, s.id, br.date_to - br.date_from, s.unit_price
FROM booking_rooms br
JOIN bookings b ON b.id = br.booking_id AND b.status <> 'cancelled'
JOIN rooms r ON r.id = br.room_id
JOIN services s ON s.hotel_id = r.hotel_id AND s.name = 'Завтрак'
WHERE random() < 0.6;

INSERT INTO booking_services (booking_room_id, service_id, quantity, unit_price)
SELECT br.id, s.id, br.date_to - br.date_from, s.unit_price
FROM booking_rooms br
JOIN bookings b ON b.id = br.booking_id AND b.status <> 'cancelled'
JOIN rooms r ON r.id = br.room_id
JOIN services s ON s.hotel_id = r.hotel_id AND s.name = 'Парковка (за сутки)'
WHERE random() < 0.25;

INSERT INTO payments (booking_id, amount, status)
SELECT t.booking_id, t.amount, t.pay_status
FROM (
    SELECT x.booking_id,
           x.amount,
           CASE x.status
               WHEN 'completed'  THEN 'paid'
               WHEN 'checked_in' THEN 'paid'
               WHEN 'confirmed'  THEN CASE WHEN x.roll < 0.7 THEN 'paid' ELSE 'pending' END
               WHEN 'pending'    THEN CASE WHEN x.roll < 0.4 THEN 'pending'
                                           WHEN x.roll < 0.5 THEN 'failed' END
               WHEN 'cancelled'  THEN CASE WHEN x.roll < 0.5 THEN 'refunded'
                                           WHEN x.roll < 0.65 THEN 'failed' END
           END AS pay_status
    FROM (
        SELECT b.id AS booking_id,
               b.status,
               (br.date_to - br.date_from) * rt.base_price + coalesce(sv.total, 0) AS amount,
               random() AS roll
        FROM bookings b
        JOIN booking_rooms br ON br.booking_id = b.id
        JOIN rooms r ON r.id = br.room_id
        JOIN room_types rt ON rt.id = r.room_type_id
        LEFT JOIN (SELECT br2.booking_id, sum(bs.quantity * bs.unit_price) AS total
                   FROM booking_services bs
                   JOIN booking_rooms br2 ON br2.id = bs.booking_room_id
                   GROUP BY br2.booking_id) sv ON sv.booking_id = b.id
    ) x
) t
WHERE t.pay_status IS NOT NULL;

UPDATE payments SET amount = 0, status = 'paid'
WHERE booking_id = '00000000-0000-0000-0000-000000000007';  

DELETE FROM payments
WHERE booking_id = '00000000-0000-0000-0000-000000000008';

UPDATE room_types SET base_price = base_price + 500
WHERE name = 'Стандарт' AND hotel_id = (SELECT id FROM hotels ORDER BY name LIMIT 1);
UPDATE room_types SET base_price = base_price + 300
WHERE name = 'Стандарт' AND hotel_id = (SELECT id FROM hotels ORDER BY name LIMIT 1);

UPDATE services SET unit_price = unit_price + 100 WHERE name = 'Завтрак';

INSERT INTO services (hotel_id, name, kind, unit_price)
SELECT id, 'Раннее заселение', 'extra', 1200 FROM hotels ORDER BY name LIMIT 1;
DELETE FROM services WHERE name = 'Раннее заселение';

COMMIT;

ANALYZE;
