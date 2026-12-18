-- +goose Up
ALTER TABLE rooms ADD CONSTRAINT rooms_number_check CHECK (number > 0);

-- +goose Down
ALTER TABLE rooms DROP CONSTRAINT rooms_number_check;
