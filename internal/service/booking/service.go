package booking

import (
	"context"

	"hotelbooking/internal/domain"
)

type Store interface {
	CreateBooking(context.Context, domain.CreateBooking) (domain.Booking, error)
	GetBooking(context.Context, string) (domain.Booking, error)
	ListBookings(context.Context, domain.BookingFilter) ([]domain.BookingSummary, error)
	AvailableRooms(context.Context, domain.Availability) ([]domain.AvailableRoom, error)
	TransitionBooking(context.Context, string, domain.BookingAction) (domain.Booking, error)
	TransitionStay(context.Context, string, string, domain.StayAction) (domain.Booking, error)
}

type Service struct {
	store Store
}

func New(store Store) *Service {
	return &Service{store: store}
}
