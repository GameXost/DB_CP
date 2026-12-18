package user

import (
	"context"

	"hotelbooking/internal/domain"
)

type Store interface {
	ListUsers(context.Context, domain.UserFilter) ([]domain.User, error)
	GetUser(context.Context, string) (domain.User, error)
	CreateUser(context.Context, domain.CreateUser) (domain.User, error)
	UpdateUser(context.Context, string, domain.UserChanges) (domain.User, error)
	DeleteUser(context.Context, string) error
}

type Service struct {
	store Store
}

func New(store Store) *Service {
	return &Service{store: store}
}
