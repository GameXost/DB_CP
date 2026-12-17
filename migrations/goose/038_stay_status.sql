-- +goose Up
ALTER TABLE public.booking_rooms
    ADD COLUMN status text NOT NULL DEFAULT 'not_checked_in'
        CHECK (status IN ('not_checked_in', 'checked_in', 'checked_out')),
    ADD COLUMN checked_in_at timestamptz,
    ADD COLUMN checked_out_at timestamptz,
    ADD CONSTRAINT booking_rooms_stay_times_check CHECK (
        (checked_in_at IS NULL OR status <> 'not_checked_in')
        AND (checked_out_at IS NULL OR status = 'checked_out')
        AND (status <> 'checked_out' OR checked_in_at IS NULL
             OR (checked_out_at IS NOT NULL AND checked_out_at >= checked_in_at))
    );

-- раньше заезжали и выезжали сразу все, время событий не записывалось
UPDATE public.booking_rooms br
SET status = CASE WHEN b.status = 'checked_in' THEN 'checked_in' ELSE 'checked_out' END
FROM public.bookings b
WHERE br.booking_id = b.id AND b.status IN ('checked_in', 'completed');

UPDATE public.bookings SET status = 'confirmed' WHERE status = 'checked_in';
ALTER TABLE public.bookings DROP CONSTRAINT bookings_status_check,
    ADD CONSTRAINT bookings_status_check
    CHECK (status IN ('pending', 'confirmed', 'completed', 'cancelled'));

-- +goose Down
-- старая схема не может сохранить частичное заселение и фактическое время
-- +goose StatementBegin
DO $$
BEGIN
    IF EXISTS (SELECT FROM public.booking_rooms WHERE checked_in_at IS NOT NULL OR checked_out_at IS NOT NULL)
       OR EXISTS (SELECT FROM public.booking_rooms GROUP BY booking_id HAVING count(DISTINCT status) > 1) THEN
        RAISE EXCEPTION 'Cannot roll back individual stays without losing history';
    END IF;
END;
$$;
-- +goose StatementEnd

ALTER TABLE public.bookings DROP CONSTRAINT bookings_status_check,
    ADD CONSTRAINT bookings_status_check
    CHECK (status IN ('pending', 'confirmed', 'checked_in', 'completed', 'cancelled'));

UPDATE public.bookings b SET status = 'checked_in'
WHERE EXISTS (SELECT FROM public.booking_rooms br WHERE br.booking_id = b.id AND br.status = 'checked_in');

ALTER TABLE public.booking_rooms DROP COLUMN status, DROP COLUMN checked_in_at, DROP COLUMN checked_out_at;
