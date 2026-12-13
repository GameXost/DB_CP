package store

import (
	"context"
	_ "embed"

	"hotelbooking/internal/domain"

	"github.com/jackc/pgx/v5"
)

//go:embed queries/hotels.sql
var hotelsSQL string

func (s *Store) ListHotels(ctx context.Context, filter domain.HotelFilter) ([]domain.Hotel, error) {
	return collect[domain.Hotel](s.list(ctx, hotelsSQL, filter.ListOptions, pgx.StrictNamedArgs{
		"search": nullableString(filter.Search),
	}))
}
