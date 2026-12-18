-- +goose Up
ALTER TABLE users ADD CONSTRAINT users_name_check CHECK (name ~ '[^[:space:]]');

-- +goose Down
ALTER TABLE users DROP CONSTRAINT users_name_check;
