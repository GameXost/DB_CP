-- +goose Up
-- в seed.sql на каждую бронь приходится один номер
WITH demo AS (
    SELECT 'user' || (1 + (i - 1) % 299) || '@example.com' AS email,
           DATE '2026-10-15' + ((i - 1) / 100) * 10 AS arrival,
           1 + i % 5 AS nights
    FROM generate_series(1, 2000) AS i
), stays AS (
    SELECT br.id, d.nights,
           p.amount - coalesce(sum(bs.unit_price::numeric * bs.quantity), 0) AS lodging
    FROM demo d
    JOIN public.users u ON u.email = d.email
    JOIN public.bookings b ON b.user_id = u.id
        AND b.created_at = least(d.arrival - 14, DATE '2026-12-06')
    JOIN public.payments p ON p.booking_id = b.id
    JOIN public.booking_rooms br ON br.booking_id = b.id
    LEFT JOIN public.booking_services bs ON bs.booking_room_id = br.id
    WHERE br.nightly_price IS NULL
      AND br.date_from = d.arrival AND br.date_to = d.arrival + d.nights
      AND NOT EXISTS (
          SELECT FROM public.booking_rooms other
          WHERE other.booking_id = b.id AND other.id <> br.id
      )
    GROUP BY br.id, d.nights, p.amount
)
UPDATE public.booking_rooms br
SET nightly_price = (s.lodging / s.nights)::bigint
FROM stays s
WHERE br.id = s.id AND br.nightly_price IS NULL
  AND s.lodging > 0 AND mod(s.lodging, s.nights) = 0;

-- +goose Down
-- при откате сохраняем восстановленные цены
SELECT 1;
