-- +goose Up
-- +goose StatementBegin
CREATE OR REPLACE FUNCTION transition_booking(target_id uuid, action text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
DECLARE
    booking_status text;
    payment_status text;
BEGIN
    SELECT status INTO booking_status FROM bookings
    WHERE id = target_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Booking does not exist' USING ERRCODE = 'HB404';
    END IF;

    SELECT status INTO payment_status FROM payments
    WHERE booking_id = target_id FOR UPDATE;

    IF booking_status = 'pending' AND action = 'cancel'
       AND (payment_status IS NULL OR payment_status IN ('pending', 'failed')) THEN
        UPDATE bookings SET status = 'cancelled' WHERE id = target_id;
    ELSIF booking_status = 'pending' AND payment_status IN ('pending', 'failed') THEN
        CASE action
            WHEN 'pay' THEN
                UPDATE payments SET status = 'paid', paid_at = now()
                WHERE booking_id = target_id;
                UPDATE bookings SET status = 'confirmed' WHERE id = target_id;
            WHEN 'fail' THEN
                UPDATE payments SET status = 'failed' WHERE booking_id = target_id;
            ELSE
                RAISE EXCEPTION 'Booking is awaiting payment' USING ERRCODE = 'HB409';
        END CASE;
    ELSIF booking_status = 'confirmed' AND payment_status = 'paid' AND action = 'refund' THEN
        UPDATE payments SET status = 'refunded' WHERE booking_id = target_id;
        UPDATE bookings SET status = 'cancelled' WHERE id = target_id;
    ELSIF booking_status = 'confirmed' AND payment_status = 'paid' AND action = 'check-in' THEN
        UPDATE bookings SET status = 'checked_in' WHERE id = target_id;
    ELSIF booking_status = 'checked_in' AND payment_status = 'paid' AND action = 'check-out' THEN
        UPDATE bookings SET status = 'completed' WHERE id = target_id;
    ELSE
        RAISE EXCEPTION 'Invalid action for current booking or payment status' USING ERRCODE = 'HB409';
    END IF;
END;
$$;
-- +goose StatementEnd

-- +goose Down
-- +goose StatementBegin
CREATE OR REPLACE FUNCTION transition_booking(target_id uuid, action text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
DECLARE
    booking_status text;
    payment_status text;
BEGIN
    SELECT status INTO booking_status FROM bookings
    WHERE id = target_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Booking does not exist' USING ERRCODE = 'HB404';
    END IF;

    SELECT status INTO payment_status FROM payments
    WHERE booking_id = target_id FOR UPDATE;

    IF booking_status = 'pending' AND payment_status IN ('pending', 'failed') THEN
        CASE action
            WHEN 'pay' THEN
                UPDATE payments SET status = 'paid', paid_at = now()
                WHERE booking_id = target_id;
                UPDATE bookings SET status = 'confirmed' WHERE id = target_id;
            WHEN 'fail' THEN
                UPDATE payments SET status = 'failed' WHERE booking_id = target_id;
            WHEN 'cancel' THEN
                UPDATE bookings SET status = 'cancelled' WHERE id = target_id;
            ELSE
                RAISE EXCEPTION 'Booking is awaiting payment' USING ERRCODE = 'HB409';
        END CASE;
    ELSIF booking_status = 'confirmed' AND payment_status = 'paid' AND action = 'refund' THEN
        UPDATE payments SET status = 'refunded' WHERE booking_id = target_id;
        UPDATE bookings SET status = 'cancelled' WHERE id = target_id;
    ELSIF booking_status = 'confirmed' AND payment_status = 'paid' AND action = 'check-in' THEN
        UPDATE bookings SET status = 'checked_in' WHERE id = target_id;
    ELSIF booking_status = 'checked_in' AND payment_status = 'paid' AND action = 'check-out' THEN
        UPDATE bookings SET status = 'completed' WHERE id = target_id;
    ELSE
        RAISE EXCEPTION 'Invalid action for current booking or payment status' USING ERRCODE = 'HB409';
    END IF;
END;
$$;
-- +goose StatementEnd
