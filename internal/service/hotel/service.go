package hotel

import (
	"context"

	"hotelbooking/internal/domain"
)

type Store interface {
	ListHotels(context.Context, domain.HotelFilter) ([]domain.Hotel, error)
	ListRoomTypes(context.Context, domain.RoomTypeFilter) ([]domain.RoomType, error)
	ListServices(context.Context, domain.ServiceFilter) ([]domain.HotelService, error)
}

type Service struct {
	store Store
}

func New(store Store) *Service {
	return &Service{store: store}
}
