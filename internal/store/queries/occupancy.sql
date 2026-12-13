WITH inventory AS (
    SELECT hotel_id, count(*) * (@date_to::date - @date_from::date) AS available_nights
    FROM rooms GROUP BY hotel_id
), occupied AS (
    SELECT br.hotel_id,
           sum(least(br.date_to, @date_to) - greatest(br.date_from, @date_from)) AS occupied_nights
    FROM booking_room_details br
    JOIN bookings b ON b.id = br.booking_id
    WHERE b.status <> 'cancelled'
      AND br.date_from < @date_to AND @date_from < br.date_to
    GROUP BY br.hotel_id
), rates AS (
    SELECT h.id AS hotel_id, h.name, coalesce(o.occupied_nights, 0) AS occupied_nights,
           coalesce(i.available_nights, 0) AS available_nights,
           coalesce(round(100.0 * o.occupied_nights / nullif(i.available_nights, 0), 2), 0)
               AS occupancy_percent
    FROM hotels h
    LEFT JOIN inventory i ON i.hotel_id = h.id
    LEFT JOIN occupied o ON o.hotel_id = h.id
)
SELECT hotel_id, name, occupied_nights, available_nights, occupancy_percent,
       dense_rank() OVER (ORDER BY occupancy_percent DESC) AS rank
FROM rates
ORDER BY rank, hotel_id
LIMIT @limit OFFSET @offset
