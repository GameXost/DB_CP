-- +goose Up
CREATE TRIGGER check_room_hotel
AFTER UPDATE OF hotel_id ON public.rooms
FOR EACH ROW WHEN (OLD.hotel_id IS DISTINCT FROM NEW.hotel_id)
EXECUTE FUNCTION public.check_booking_hotel();

-- +goose Down
DROP TRIGGER check_room_hotel ON public.rooms;
