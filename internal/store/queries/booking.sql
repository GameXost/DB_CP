SELECT b.id, b.user_id, b.status, b.created_at,
       p.id AS payment_id, p.amount, p.status AS payment_status, p.paid_at,
       d.id AS booking_room_id, d.room_id, d.hotel_id, d.number,
       d.date_from, d.date_to, d.nightly_price, d.stay_status, d.checked_in_at, d.checked_out_at,
       bs.service_id, s.name, bs.quantity, bs.unit_price
FROM bookings b
LEFT JOIN payments p ON p.booking_id = b.id
LEFT JOIN booking_room_details d ON d.booking_id = b.id
LEFT JOIN booking_services bs ON bs.booking_room_id = d.id
LEFT JOIN services s ON s.id = bs.service_id
WHERE b.id = @booking_id
ORDER BY d.date_from, d.number, d.id, s.name, s.id
