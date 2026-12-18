package report

import (
	"context"

	"hotelbooking/internal/domain"
)

type Store interface {
	Arrivals(context.Context, domain.ReportPeriod) ([]domain.Arrival, error)
	PendingBookings(context.Context, domain.Page) ([]domain.PendingBooking, error)
	ServiceSales(context.Context, domain.ReportPeriod) ([]domain.ServiceSale, error)
	RepeatGuests(context.Context, domain.Page) ([]domain.RepeatGuest, error)
	HotelOccupancy(context.Context, domain.ReportPeriod) ([]domain.Occupancy, error)
	MonthlyRevenue(context.Context, domain.Page) ([]domain.RevenueMonth, error)
}

type Service struct {
	store Store
}

func New(store Store) *Service {
	return &Service{store: store}
}
