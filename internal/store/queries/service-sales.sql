SELECT hotel_id, service_id, name, sum(quantity) AS quantity, sum(amount) AS amount
FROM service_sales
WHERE date_from >= @date_from AND date_from < @date_to
GROUP BY hotel_id, service_id, name
ORDER BY amount DESC, service_id
LIMIT @limit OFFSET @offset
