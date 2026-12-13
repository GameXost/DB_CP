SELECT b.id, b.user_id, b.status, b.created_at,
       p.id AS payment_id, p.amount, p.status AS payment_status, p.paid_at
FROM bookings b
LEFT JOIN payments p ON p.booking_id = b.id
WHERE (@user_id::uuid IS NULL OR b.user_id = @user_id)
  AND (@status::text IS NULL OR b.status = @status)
ORDER BY CASE WHEN @sort = 'status' THEN b.status END,
         CASE WHEN @sort = '-status' THEN b.status END DESC,
         CASE WHEN @sort = '-id' THEN b.id END DESC,
         CASE WHEN @sort <> '-id' THEN b.id END
LIMIT @limit OFFSET @offset
