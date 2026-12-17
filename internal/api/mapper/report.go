package mapper

import (
	"time"

	"hotelbooking/internal/domain"
)

type ArrivalResponse struct {
	BookingID     string            `json:"booking_id"`
	UserID        string            `json:"user_id"`
	HotelID       string            `json:"hotel_id"`
	RoomID        string            `json:"room_id"`
	Number        int32             `json:"number"`
	DateFrom      string            `json:"date_from"`
	DateTo        string            `json:"date_to"`
	BookingRoomID string            `json:"booking_room_id"`
	StayStatus    domain.StayStatus `json:"stay_status"`
}

type PendingBookingResponse struct {
	BookingID    string  `json:"booking_id"`
	UserID       string  `json:"user_id"`
	Amount       *int64  `json:"amount"`
	FirstArrival *string `json:"first_arrival"`
}

type ServiceSaleResponse struct {
	HotelID   string `json:"hotel_id"`
	ServiceID string `json:"service_id"`
	Name      string `json:"name"`
	Quantity  int64  `json:"quantity"`
	Amount    int64  `json:"amount"`
}

type RepeatGuestResponse struct {
	UserID       string `json:"user_id"`
	Name         string `json:"name"`
	BookingCount int64  `json:"booking_count"`
}

type OccupancyResponse struct {
	HotelID          string  `json:"hotel_id"`
	Name             string  `json:"name"`
	OccupiedNights   int64   `json:"occupied_nights"`
	AvailableNights  int64   `json:"available_nights"`
	OccupancyPercent float64 `json:"occupancy_percent"`
	Rank             int64   `json:"rank"`
}

type RevenueMonthResponse struct {
	Month        string `json:"month"`
	BookingCount int64  `json:"booking_count"`
	Amount       int64  `json:"amount"`
	AmountChange *int64 `json:"amount_change"`
}

func Arrival(r domain.Arrival) ArrivalResponse {
	return ArrivalResponse{
		BookingID: r.BookingID, UserID: r.UserID, HotelID: r.HotelID, RoomID: r.RoomID,
		Number: r.Number, DateFrom: r.DateFrom.Format(time.DateOnly), DateTo: r.DateTo.Format(time.DateOnly),
		BookingRoomID: r.BookingRoomID, StayStatus: r.StayStatus,
	}
}

func PendingBooking(r domain.PendingBooking) PendingBookingResponse {
	result := PendingBookingResponse{BookingID: r.BookingID, UserID: r.UserID, Amount: r.Amount}
	if r.FirstArrival != nil {
		date := r.FirstArrival.Format(time.DateOnly)
		result.FirstArrival = &date
	}
	return result
}

func ServiceSale(r domain.ServiceSale) ServiceSaleResponse {
	return ServiceSaleResponse(r)
}

func RepeatGuest(r domain.RepeatGuest) RepeatGuestResponse {
	return RepeatGuestResponse(r)
}

func Occupancy(r domain.Occupancy) OccupancyResponse {
	return OccupancyResponse(r)
}

func RevenueMonth(r domain.RevenueMonth) RevenueMonthResponse {
	return RevenueMonthResponse{
		Month: r.Month.Format(time.DateOnly), BookingCount: r.BookingCount,
		Amount: r.Amount, AmountChange: r.AmountChange,
	}
}
