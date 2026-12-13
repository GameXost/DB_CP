package mapper

import "hotelbooking/internal/domain"

type HotelResponse struct {
	ID      string `json:"id"`
	Name    string `json:"name"`
	Address string `json:"address"`
}

type RoomTypeResponse struct {
	ID        string `json:"id"`
	HotelID   string `json:"hotel_id"`
	Name      string `json:"name"`
	Capacity  int32  `json:"capacity"`
	BasePrice int64  `json:"base_price"`
}

type HotelServiceResponse struct {
	ID        string `json:"id"`
	HotelID   string `json:"hotel_id"`
	Name      string `json:"name"`
	Kind      string `json:"kind"`
	UnitPrice int64  `json:"unit_price"`
}

func Hotel(h domain.Hotel) HotelResponse { return HotelResponse(h) }

func RoomType(t domain.RoomType) RoomTypeResponse { return RoomTypeResponse(t) }

func HotelService(s domain.HotelService) HotelServiceResponse { return HotelServiceResponse(s) }
