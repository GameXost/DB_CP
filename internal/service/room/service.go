package room

import (
	"context"

	"hotelbooking/internal/domain"
)

type Store interface {
	ListRooms(context.Context, domain.RoomFilter) ([]domain.Room, error)
	GetRoom(context.Context, string) (domain.Room, error)
	CreateRoom(context.Context, domain.CreateRoom) (domain.Room, error)
	UpdateRoom(context.Context, string, int32) (domain.Room, error)
	DeleteRoom(context.Context, string) error
}

type Service struct {
	store Store
}

func New(store Store) *Service {
	return &Service{store: store}
}
