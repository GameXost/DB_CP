BEGIN;

ALTER TABLE bookings ADD COLUMN created_at timestamptz NOT NULL DEFAULT now();
ALTER TABLE payments ADD COLUMN paid_at timestamptz;

UPDATE bookings b
SET created_at = LEAST(t.first_date - 14, CURRENT_DATE)
FROM (SELECT booking_id, min(date_from) AS first_date
      FROM booking_rooms
      GROUP BY booking_id) t
WHERE t.booking_id = b.id;

UPDATE payments p
SET paid_at = LEAST(b.created_at + interval '1 day', now())
FROM bookings b
WHERE b.id = p.booking_id
  AND p.status IN ('paid', 'refunded');

ALTER TABLE bookings
    ADD CONSTRAINT bookings_status_check
    CHECK (status IN ('pending', 'confirmed', 'checked_in', 'completed', 'cancelled'));

ALTER TABLE payments
    ADD CONSTRAINT payments_status_check
    CHECK (status IN ('pending', 'paid', 'failed', 'refunded')),
    ADD CONSTRAINT payments_paid_at_check
    CHECK (status <> 'paid' OR paid_at IS NOT NULL);

COMMIT;
