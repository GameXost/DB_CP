-- +goose Up
CREATE OR REPLACE TRIGGER prepare_booking_service BEFORE INSERT ON booking_services
FOR EACH ROW EXECUTE FUNCTION prepare_booking_service();

-- +goose Down
DROP TRIGGER prepare_booking_service ON booking_services;
