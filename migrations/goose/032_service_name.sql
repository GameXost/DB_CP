-- +goose Up
ALTER TABLE services ADD CONSTRAINT services_name_check CHECK (name ~ '[^[:space:]]');

-- +goose Down
ALTER TABLE services DROP CONSTRAINT services_name_check;
