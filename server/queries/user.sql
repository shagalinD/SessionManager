-- CREATE TABLE users (
--   id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
--   email TEXT UNIQUE NOT NULL,
--   password_hash TEXT NOT NULL,
--   created_at TIMESTAMPTZ DEFAULT NOW(),
--   updated_at TIMESTAMPTZ
-- );

-- name: CreateUser :one
INSERT INTO users (email, password_hash) 
VALUES ($1, $2)
RETURNING id;

-- name: GetUserByEmail :one
SELECT id, email, password_hash
FROM users
WHERE email = $1;

-- name: GetUserByID :one
SELECT id, email, password_hash
FROM users
WHERE id = $1;