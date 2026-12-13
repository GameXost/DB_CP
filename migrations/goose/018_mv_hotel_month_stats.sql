-- +goose Up
-- в старом снимке нет счётчика оплаченных броней
DROP MATERIALIZED VIEW IF EXISTS public.mv_hotel_month_stats;
CREATE MATERIALIZED VIEW public.mv_hotel_month_stats AS
SELECT hotel_id, hotel,
       DATE_TRUNC('month', date_from)::date AS month,
       COUNT(DISTINCT booking_id) AS bookings_count,
       SUM(nights) AS nights,
       COUNT(*) FILTER (WHERE first_room AND payment_status = 'paid') AS paid_count,
       COALESCE(SUM(amount) FILTER (
           WHERE first_room AND payment_status = 'paid'
       ), 0) AS revenue
FROM public.v_booking_details
WHERE booking_status <> 'cancelled'
GROUP BY hotel_id, hotel, DATE_TRUNC('month', date_from);

-- +goose Down
DROP MATERIALIZED VIEW public.mv_hotel_month_stats;
