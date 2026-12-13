package store

import (
	"context"
	_ "embed"

	"hotelbooking/internal/domain"

	"github.com/jackc/pgx/v5"
)

//go:embed queries/room-types.sql
var roomTypesSQL string

func (s *Store) ListRoomTypes(ctx context.Context, filter domain.RoomTypeFilter) ([]domain.RoomType, error) {
	return collect[domain.RoomType](s.list(ctx, roomTypesSQL, filter.ListOptions, pgx.StrictNamedArgs{
		"search":   nullableString(filter.Search),
		"hotel_id": nullableString(filter.HotelID),
	}))
}
