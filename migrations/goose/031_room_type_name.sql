-- +goose Up
ALTER TABLE public.room_types ADD CONSTRAINT room_types_name_check CHECK (name ~ '[^[:space:]]');

-- +goose Down
ALTER TABLE public.room_types DROP CONSTRAINT room_types_name_check;
