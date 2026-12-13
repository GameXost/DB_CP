INSERT INTO users (name, email, phone)
VALUES (@name, @email, @phone)
RETURNING id, name, email, phone
