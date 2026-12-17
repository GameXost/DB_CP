-- +goose Up
ALTER TABLE public.services ADD CONSTRAINT services_name_check CHECK (name ~ '[^[:space:]]');

-- +goose Down
ALTER TABLE public.services DROP CONSTRAINT services_name_check;
