BEGIN;

CREATE TYPE public.service_kind AS ENUM ('meal_plan', 'extra');

CREATE TABLE services (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    hotel_id uuid NOT NULL REFERENCES hotels (id),
    name text NOT NULL,
    kind public.service_kind NOT NULL,
    unit_price bigint NOT NULL CHECK (unit_price >= 0),
    UNIQUE (hotel_id, name)
);

CREATE TABLE booking_services (
    booking_room_id uuid NOT NULL REFERENCES booking_rooms (id) ON DELETE CASCADE,
    service_id uuid NOT NULL REFERENCES services (id),
    quantity integer NOT NULL CHECK (quantity > 0),
    unit_price bigint NOT NULL CHECK (unit_price >= 0),
    PRIMARY KEY (booking_room_id, service_id)
);

COMMIT;
