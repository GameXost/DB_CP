-- +goose Up
ALTER TABLE public.rooms ADD CONSTRAINT rooms_number_check CHECK (number > 0);

-- +goose Down
ALTER TABLE public.rooms DROP CONSTRAINT rooms_number_check;
