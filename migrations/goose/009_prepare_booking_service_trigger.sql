-- +goose Up
CREATE OR REPLACE TRIGGER prepare_booking_service BEFORE INSERT ON public.booking_services
FOR EACH ROW EXECUTE FUNCTION public.prepare_booking_service();

-- +goose Down
DROP TRIGGER prepare_booking_service ON public.booking_services;
