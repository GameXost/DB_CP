package service

import (
	"context"

	"hotelbooking/internal/domain"
)

func (s *Service) ListRooms(ctx context.Context, filter domain.RoomFilter) ([]domain.Room, error) {
	return s.store.ListRooms(ctx, filter)
}

func (s *Service) GetRoom(ctx context.Context, id string) (domain.Room, error) {
	return s.store.GetRoom(ctx, id)
}

func (s *Service) CreateRoom(ctx context.Context, input domain.CreateRoom) (domain.Room, error) {
	return s.store.CreateRoom(ctx, input)
}

func (s *Service) UpdateRoom(ctx context.Context, id string, number int32) (domain.Room, error) {
	return s.store.UpdateRoom(ctx, id, number)
}

func (s *Service) DeleteRoom(ctx context.Context, id string) error {
	return s.store.DeleteRoom(ctx, id)
}
