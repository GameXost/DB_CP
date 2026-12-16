-- +goose Up
CREATE INDEX booking_rooms_departure_idx ON public.booking_rooms (room_id, date_to)
    INCLUDE (date_from, booking_id);

-- +goose Down
DROP INDEX public.booking_rooms_departure_idx;
