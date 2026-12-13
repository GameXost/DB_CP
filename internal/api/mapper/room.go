package mapper

import (
	"strings"

	"hotelbooking/internal/domain"
)

type RoomResponse struct {
	ID         string `json:"id"`
	HotelID    string `json:"hotel_id"`
	RoomTypeID string `json:"room_type_id"`
	Number     int32  `json:"number"`
}

func Room(room domain.Room) RoomResponse { return RoomResponse(room) }

type CreateRoomRequest struct {
	HotelID    string `json:"hotel_id"`
	RoomTypeID string `json:"room_type_id"`
	Number     int32  `json:"number"`
}

type UpdateRoomRequest struct {
	Number int32 `json:"number"`
}

func (body CreateRoomRequest) ToDomain() (domain.CreateRoom, error) {
	body.HotelID = strings.TrimSpace(body.HotelID)
	body.RoomTypeID = strings.TrimSpace(body.RoomTypeID)
	if !domain.ValidID(body.HotelID) || !domain.ValidID(body.RoomTypeID) {
		return domain.CreateRoom{}, &domain.Problem{Kind: domain.Invalid, Message: "hotel_id and room_type_id must be UUIDs"}
	}
	return domain.CreateRoom(body), nil
}

type AvailableRoomResponse struct {
	ID         string `json:"id"`
	HotelID    string `json:"hotel_id"`
	RoomTypeID string `json:"room_type_id"`
	Number     int32  `json:"number"`
	Capacity   int32  `json:"capacity"`
	BasePrice  int64  `json:"base_price"`
}

func AvailableRoom(room domain.AvailableRoom) AvailableRoomResponse {
	return AvailableRoomResponse(room)
}
