-- +goose Up
ALTER TABLE room_types ADD CONSTRAINT room_types_name_check CHECK (name ~ '[^[:space:]]');

-- +goose Down
ALTER TABLE room_types DROP CONSTRAINT room_types_name_check;
