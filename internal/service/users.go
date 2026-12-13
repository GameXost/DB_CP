package service

import (
	"context"

	"hotelbooking/internal/domain"
)

func (s *Service) ListUsers(ctx context.Context, filter domain.UserFilter) ([]domain.User, error) {
	return s.store.ListUsers(ctx, filter)
}

func (s *Service) GetUser(ctx context.Context, id string) (domain.User, error) {
	return s.store.GetUser(ctx, id)
}

func (s *Service) CreateUser(ctx context.Context, input domain.CreateUser) (domain.User, error) {
	return s.store.CreateUser(ctx, input)
}

func (s *Service) UpdateUser(ctx context.Context, id string, changes domain.UserChanges) (domain.User, error) {
	return s.store.UpdateUser(ctx, id, changes)
}

func (s *Service) DeleteUser(ctx context.Context, id string) error {
	return s.store.DeleteUser(ctx, id)
}
