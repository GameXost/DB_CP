package store

import (
	"context"
	_ "embed"

	"hotelbooking/internal/domain"

	"github.com/jackc/pgx/v5"
)

//go:embed queries/create-booking.sql
var createBookingSQL string

//go:embed queries/transition-booking.sql
var transitionBookingSQL string

//go:embed queries/transition-stay.sql
var transitionStaySQL string

//go:embed queries/booking.sql
var bookingDetailsSQL string

//go:embed queries/bookings.sql
var bookingListSQL string

//go:embed queries/available.sql
var availableRoomsSQL string

func (s *Store) CreateBooking(ctx context.Context, input domain.CreateBooking) (domain.Booking, error) {
	return s.changeBooking(ctx, func(tx pgx.Tx) (string, error) {
		var id string
		err := tx.QueryRow(ctx, createBookingSQL, pgx.StrictNamedArgs{
			"user_id": input.UserID,
			"rooms":   input.Rooms,
		}).Scan(&id)
		return id, err
	})
}

func (s *Store) TransitionBooking(ctx context.Context, id string, action domain.BookingAction) (domain.Booking, error) {
	return s.changeBooking(ctx, func(tx pgx.Tx) (string, error) {
		_, err := tx.Exec(ctx, transitionBookingSQL, pgx.StrictNamedArgs{
			"booking_id": id,
			"action":     string(action),
		})
		return id, err
	})
}

func (s *Store) TransitionStay(ctx context.Context, bookingID, bookingRoomID string, action domain.StayAction) (domain.Booking, error) {
	return s.changeBooking(ctx, func(tx pgx.Tx) (string, error) {
		_, err := tx.Exec(ctx, transitionStaySQL, pgx.StrictNamedArgs{
			"booking_id":      bookingID,
			"booking_room_id": nullableString(bookingRoomID),
			"action":          string(action),
		})
		return bookingID, err
	})
}

func (s *Store) changeBooking(ctx context.Context, change func(pgx.Tx) (string, error)) (domain.Booking, error) {
	var result domain.Booking
	err := pgx.BeginTxFunc(ctx, s.pool, pgx.TxOptions{IsoLevel: pgx.ReadCommitted}, func(tx pgx.Tx) error {
		id, err := change(tx)
		if err != nil {
			return err
		}
		result, err = readBooking(ctx, tx, id)
		return err
	})
	return result, translate(err)
}

func (s *Store) GetBooking(ctx context.Context, id string) (domain.Booking, error) {
	return readBooking(ctx, s.pool, id)
}

func (s *Store) ListBookings(ctx context.Context, options domain.BookingFilter) ([]domain.BookingSummary, error) {
	return collectBookings(s.pool.Query(ctx, bookingListSQL, pgx.StrictNamedArgs{
		"user_id": nullableString(options.UserID),
		"status":  nullableString(string(options.Status)),
		"sort":    options.Sort,
		"limit":   options.Limit,
		"offset":  options.Offset,
	}))
}

func (s *Store) AvailableRooms(ctx context.Context, filter domain.Availability) ([]domain.AvailableRoom, error) {
	return collect[domain.AvailableRoom](s.pool.Query(ctx, availableRoomsSQL, pgx.StrictNamedArgs{
		"hotel_id":  nullableString(filter.HotelID),
		"date_from": filter.Start,
		"date_to":   filter.End,
		"limit":     filter.Limit,
		"offset":    filter.Offset,
	}))
}
