-- +goose Up
ALTER TABLE hotels ADD CONSTRAINT hotels_name_check CHECK (name ~ '[^[:space:]]');

-- +goose Down
ALTER TABLE hotels DROP CONSTRAINT hotels_name_check;
