package store

import (
	"context"
	_ "embed"

	"hotelbooking/internal/domain"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgtype"
)

//go:embed queries/rooms.sql
var roomsSQL string

//go:embed queries/room.sql
var roomSQL string

//go:embed queries/create-room.sql
var createRoomSQL string

//go:embed queries/update-room.sql
var updateRoomSQL string

//go:embed queries/delete-room.sql
var deleteRoomSQL string

func (s *Store) ListRooms(ctx context.Context, filter domain.RoomFilter) ([]domain.Room, error) {
	rows, err := s.list(ctx, roomsSQL, filter.ListOptions, pgx.StrictNamedArgs{
		"hotel_id":     nullableString(filter.HotelID),
		"room_type_id": nullableString(filter.RoomTypeID),
	})
	return scanRows(rows, err, scanRoom)
}

func (s *Store) GetRoom(ctx context.Context, id string) (domain.Room, error) {
	return scanRoom(s.pool.QueryRow(ctx, roomSQL, pgx.StrictNamedArgs{"id": id}))
}

func (s *Store) CreateRoom(ctx context.Context, input domain.CreateRoom) (domain.Room, error) {
	return scanRoom(s.pool.QueryRow(ctx, createRoomSQL, pgx.StrictNamedArgs{
		"hotel_id":     input.HotelID,
		"room_type_id": input.RoomTypeID,
		"number":       input.Number,
	}))
}

func (s *Store) UpdateRoom(ctx context.Context, id string, number int32) (domain.Room, error) {
	return scanRoom(s.pool.QueryRow(ctx, updateRoomSQL, pgx.StrictNamedArgs{
		"id":     id,
		"number": number,
	}))
}

func (s *Store) DeleteRoom(ctx context.Context, id string) error {
	return deleted(s.pool.Exec(ctx, deleteRoomSQL, pgx.StrictNamedArgs{"id": id}))
}

func scanRoom(row pgx.Row) (domain.Room, error) {
	var id, hotelID, roomTypeID pgtype.UUID
	var number int32
	err := row.Scan(&id, &hotelID, &roomTypeID, &number)
	return domain.Room{
		ID: id.String(), HotelID: hotelID.String(), RoomTypeID: roomTypeID.String(), Number: number,
	}, translate(err)
}
