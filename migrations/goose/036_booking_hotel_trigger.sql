-- +goose Up
CREATE TRIGGER check_booking_hotel
AFTER INSERT OR UPDATE OF booking_id, room_id ON public.booking_rooms
FOR EACH ROW EXECUTE FUNCTION public.check_booking_hotel();

-- +goose Down
DROP TRIGGER check_booking_hotel ON public.booking_rooms;
