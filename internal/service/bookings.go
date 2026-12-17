package service

import (
	"context"

	"hotelbooking/internal/domain"
)

func (s *Service) CreateBooking(ctx context.Context, input domain.CreateBooking) (domain.Booking, error) {
	return s.store.CreateBooking(ctx, input)
}

func (s *Service) GetBooking(ctx context.Context, id string) (domain.Booking, error) {
	return s.store.GetBooking(ctx, id)
}

func (s *Service) ListBookings(ctx context.Context, filter domain.BookingFilter) ([]domain.BookingSummary, error) {
	return s.store.ListBookings(ctx, filter)
}

func (s *Service) AvailableRooms(ctx context.Context, filter domain.Availability) ([]domain.AvailableRoom, error) {
	return s.store.AvailableRooms(ctx, filter)
}

func (s *Service) TransitionBooking(ctx context.Context, id string, action domain.BookingAction) (domain.Booking, error) {
	return s.store.TransitionBooking(ctx, id, action)
}

func (s *Service) TransitionStay(ctx context.Context, bookingID, bookingRoomID string, action domain.StayAction) (domain.Booking, error) {
	return s.store.TransitionStay(ctx, bookingID, bookingRoomID, action)
}
