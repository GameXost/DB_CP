-- +goose Up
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

-- +goose Down
DROP VIEW public.v_unpaid_bookings;
