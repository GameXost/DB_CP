-- +goose Up
CREATE OR REPLACE VIEW public.service_sales AS
SELECT bs.service_id, s.name, s.hotel_id, br.date_from, bs.quantity,
       bs.unit_price::numeric * bs.quantity AS amount
FROM public.booking_services bs
JOIN public.services s ON s.id = bs.service_id
JOIN public.booking_rooms br ON br.id = bs.booking_room_id
JOIN public.payments p ON p.booking_id = br.booking_id
WHERE p.status = 'paid';

-- +goose Down
DROP VIEW public.service_sales;
