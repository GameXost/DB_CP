-- +goose Up
CREATE OR REPLACE TRIGGER prepare_booking_room BEFORE INSERT ON public.booking_rooms
FOR EACH ROW EXECUTE FUNCTION public.prepare_booking_room();

-- +goose Down
DROP TRIGGER prepare_booking_room ON public.booking_rooms;
