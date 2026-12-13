package service

import (
	"context"

	"hotelbooking/internal/domain"
)

func (s *Service) Arrivals(ctx context.Context, period domain.ReportPeriod) ([]domain.Arrival, error) {
	return s.store.Arrivals(ctx, period)
}

func (s *Service) PendingBookings(ctx context.Context, page domain.Page) ([]domain.PendingBooking, error) {
	return s.store.PendingBookings(ctx, page)
}

func (s *Service) ServiceSales(ctx context.Context, period domain.ReportPeriod) ([]domain.ServiceSale, error) {
	return s.store.ServiceSales(ctx, period)
}

func (s *Service) RepeatGuests(ctx context.Context, page domain.Page) ([]domain.RepeatGuest, error) {
	return s.store.RepeatGuests(ctx, page)
}

func (s *Service) HotelOccupancy(ctx context.Context, period domain.ReportPeriod) ([]domain.Occupancy, error) {
	return s.store.HotelOccupancy(ctx, period)
}

func (s *Service) MonthlyRevenue(ctx context.Context, page domain.Page) ([]domain.RevenueMonth, error) {
	return s.store.MonthlyRevenue(ctx, page)
}
