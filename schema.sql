BEGIN;

CREATE TABLE users (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    name text NOT NULL,
    email text UNIQUE,
    phone text UNIQUE
);

CREATE TABLE hotels (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    name text NOT NULL,
    address text NOT NULL,
    UNIQUE (name, address)
);

CREATE TABLE room_types (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    hotel_id uuid NOT NULL REFERENCES hotels (id),
    name text NOT NULL,
    capacity integer NOT NULL CHECK (capacity > 0),
    base_price bigint NOT NULL CHECK (base_price > 0),
    UNIQUE (hotel_id, name),
    UNIQUE (hotel_id, id)
);

CREATE TABLE rooms (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    hotel_id uuid NOT NULL,
    room_type_id uuid NOT NULL,
    number integer NOT NULL,
    FOREIGN KEY (hotel_id, room_type_id) REFERENCES room_types (hotel_id, id),
    UNIQUE (hotel_id, number)
);

CREATE TABLE bookings (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id uuid NOT NULL REFERENCES users (id),
    status text NOT NULL
);

CREATE TABLE booking_rooms (
    booking_id uuid NOT NULL REFERENCES bookings (id) ON DELETE CASCADE,
    room_id uuid NOT NULL REFERENCES rooms (id),
    date_from date NOT NULL,
    date_to date NOT NULL CHECK (date_to > date_from),
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    CONSTRAINT booking_rooms_room_booking_key UNIQUE (room_id, booking_id)
);

CREATE TABLE payments (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    booking_id uuid NOT NULL UNIQUE REFERENCES bookings (id) ON DELETE CASCADE,
    amount bigint NOT NULL CHECK (amount >= 0),
    status text NOT NULL
);

COMMIT;
