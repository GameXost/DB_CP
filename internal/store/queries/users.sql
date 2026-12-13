SELECT t.id, t.name, t.email, t.phone
FROM users t
WHERE (@search::text IS NULL OR strpos(lower(t.name), lower(@search)) > 0)
ORDER BY %s
LIMIT @limit OFFSET @offset
