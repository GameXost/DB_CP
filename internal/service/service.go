package service

import (
	"context"

	"hotelbooking/internal/domain"
)

type Store interface {
	CreateBooking(context.Context, domain.CreateBooking) (domain.Booking, error)
	TransitionBooking(context.Context, string, domain.BookingAction) (domain.Booking, error)
	TransitionStay(context.Context, string, string, domain.StayAction) (domain.Booking, error)
	GetBooking(context.Context, string) (domain.Booking, error)
	ListBookings(context.Context, domain.BookingFilter) ([]domain.BookingSummary, error)
	AvailableRooms(context.Context, domain.Availability) ([]domain.AvailableRoom, error)
	Ping(context.Context) error

	ListUsers(context.Context, domain.UserFilter) ([]domain.User, error)
	GetUser(context.Context, string) (domain.User, error)
	CreateUser(context.Context, domain.CreateUser) (domain.User, error)
	UpdateUser(context.Context, string, domain.UserChanges) (domain.User, error)
	DeleteUser(context.Context, string) error

	ListRooms(context.Context, domain.RoomFilter) ([]domain.Room, error)
	GetRoom(context.Context, string) (domain.Room, error)
	CreateRoom(context.Context, domain.CreateRoom) (domain.Room, error)
	UpdateRoom(context.Context, string, int32) (domain.Room, error)
	DeleteRoom(context.Context, string) error

	ListHotels(context.Context, domain.HotelFilter) ([]domain.Hotel, error)
	ListRoomTypes(context.Context, domain.RoomTypeFilter) ([]domain.RoomType, error)
	ListServices(context.Context, domain.ServiceFilter) ([]domain.HotelService, error)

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

func (s *Service) Ping(ctx context.Context) error {
	return s.store.Ping(ctx)
}
