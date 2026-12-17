-- +goose Up
ALTER TABLE public.users ADD CONSTRAINT users_name_check CHECK (name ~ '[^[:space:]]');

-- +goose Down
ALTER TABLE public.users DROP CONSTRAINT users_name_check;
