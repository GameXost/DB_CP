-- +goose Up
ALTER TABLE public.hotels ADD CONSTRAINT hotels_name_check CHECK (name ~ '[^[:space:]]');

-- +goose Down
ALTER TABLE public.hotels DROP CONSTRAINT hotels_name_check;
