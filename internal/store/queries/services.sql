SELECT t.id, t.hotel_id, t.name, t.kind, t.unit_price
FROM services t
WHERE (@search::text IS NULL OR strpos(lower(t.name), lower(@search)) > 0)
  AND (@hotel_id::uuid IS NULL OR t.hotel_id = @hotel_id)
  AND (@kind::service_kind IS NULL OR t.kind = @kind)
ORDER BY %s
LIMIT @limit OFFSET @offset
