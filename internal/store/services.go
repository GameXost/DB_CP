package store

import (
	"context"
	_ "embed"

	"hotelbooking/internal/domain"

	"github.com/jackc/pgx/v5"
)

//go:embed queries/services.sql
var servicesSQL string

func (s *Store) ListServices(ctx context.Context, filter domain.ServiceFilter) ([]domain.HotelService, error) {
	return collect[domain.HotelService](s.list(ctx, servicesSQL, filter.ListOptions, pgx.StrictNamedArgs{
		"search":   nullableString(filter.Search),
		"hotel_id": nullableString(filter.HotelID),
		"kind":     nullableString(filter.Kind),
	}))
}
