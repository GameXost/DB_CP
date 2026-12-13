package service

import (
	"context"

	"hotelbooking/internal/domain"
)

func (s *Service) ListHotels(ctx context.Context, filter domain.HotelFilter) ([]domain.Hotel, error) {
	return s.store.ListHotels(ctx, filter)
}

func (s *Service) ListRoomTypes(ctx context.Context, filter domain.RoomTypeFilter) ([]domain.RoomType, error) {
	return s.store.ListRoomTypes(ctx, filter)
}

func (s *Service) ListServices(ctx context.Context, filter domain.ServiceFilter) ([]domain.HotelService, error) {
	return s.store.ListServices(ctx, filter)
}
