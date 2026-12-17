package mapper

import (
	"time"

	"hotelbooking/internal/domain"
)

type CreateBookingRequest struct {
	UserID string        `json:"user_id"`
	Rooms  []RoomRequest `json:"rooms"`
}

type StayRequest struct {
	BookingRoomID string `json:"booking_room_id"`
}

type RoomRequest struct {
	RoomID   string           `json:"room_id"`
	DateFrom string           `json:"date_from"`
	DateTo   string           `json:"date_to"`
	Services []ServiceRequest `json:"services,omitempty"`
}

type ServiceRequest struct {
	ServiceID string `json:"service_id"`
	Quantity  *int32 `json:"quantity,omitempty"`
}

func (body CreateBookingRequest) ToDomain() (domain.CreateBooking, error) {
	input := domain.CreateBooking{UserID: body.UserID, Rooms: make([]domain.RoomStay, len(body.Rooms))}
	for j, room := range body.Rooms {
		from, err := domain.ParseDate(room.DateFrom)
		if err != nil {
			return domain.CreateBooking{}, err
		}
		to, err := domain.ParseDate(room.DateTo)
		if err != nil {
			return domain.CreateBooking{}, err
		}
		input.Rooms[j] = domain.RoomStay{
			RoomID: room.RoomID, DateFrom: from, DateTo: to,
			Services: Slice(room.Services, func(s ServiceRequest) domain.ServiceRequest {
				return domain.ServiceRequest(s)
			}),
		}
	}
	return input, input.Validate()
}

type BookingSummaryResponse struct {
	ID        string               `json:"id"`
	UserID    string               `json:"user_id"`
	Status    domain.BookingStatus `json:"status"`
	CreatedAt time.Time            `json:"created_at"`
	Payment   *PaymentResponse     `json:"payment"`
}

type BookingResponse struct {
	BookingSummaryResponse
	Rooms []BookedRoomResponse `json:"rooms"`
}

type BookedRoomResponse struct {
	ID           string                  `json:"id"`
	RoomID       string                  `json:"room_id"`
	HotelID      string                  `json:"hotel_id"`
	Number       int32                   `json:"number"`
	DateFrom     string                  `json:"date_from"`
	DateTo       string                  `json:"date_to"`
	NightlyPrice *int64                  `json:"nightly_price"`
	Status       domain.StayStatus       `json:"status"`
	CheckedInAt  *time.Time              `json:"checked_in_at"`
	CheckedOutAt *time.Time              `json:"checked_out_at"`
	Services     []BookedServiceResponse `json:"services"`
}

type BookedServiceResponse struct {
	ServiceID string `json:"service_id"`
	Name      string `json:"name"`
	Quantity  int32  `json:"quantity"`
	UnitPrice int64  `json:"unit_price"`
}

func BookingSummary(b domain.BookingSummary) BookingSummaryResponse {
	return BookingSummaryResponse{
		ID: b.ID, UserID: b.UserID, Status: b.Status, CreatedAt: b.CreatedAt,
		Payment: (*PaymentResponse)(b.Payment),
	}
}

func Booking(b domain.Booking) BookingResponse {
	return BookingResponse{
		BookingSummaryResponse: BookingSummary(b.BookingSummary),
		Rooms:                  Slice(b.Rooms, bookedRoom),
	}
}

func bookedRoom(room domain.BookedRoom) BookedRoomResponse {
	return BookedRoomResponse{
		ID: room.ID, RoomID: room.RoomID, HotelID: room.HotelID, Number: room.Number,
		DateFrom: room.DateFrom.Format(time.DateOnly), DateTo: room.DateTo.Format(time.DateOnly),
		NightlyPrice: room.NightlyPrice,
		Status:       room.Status, CheckedInAt: room.CheckedInAt, CheckedOutAt: room.CheckedOutAt,
		Services: Slice(room.Services, func(s domain.BookedService) BookedServiceResponse {
			return BookedServiceResponse(s)
		}),
	}
}
