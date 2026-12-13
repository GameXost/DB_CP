UPDATE users
SET name = coalesce(@name, name),
    email = CASE WHEN @email_set THEN @email ELSE email END,
    phone = CASE WHEN @phone_set THEN @phone ELSE phone END
WHERE id = @id
RETURNING id, name, email, phone
