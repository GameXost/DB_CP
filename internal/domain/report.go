package domain

import "time"

type ReportPeriod struct {
	Page
	From time.Time
	To   time.Time
}

type Arrival struct {
	BookingID     string
	UserID        string
	HotelID       string
	RoomID        string
	Number        int32
	DateFrom      time.Time
	DateTo        time.Time
	BookingRoomID string
	StayStatus    StayStatus
}

type PendingBooking struct {
	BookingID    string
	UserID       string
	Amount       *int64
	FirstArrival *time.Time
}

type ServiceSale struct {
	HotelID   string
	ServiceID string
	Name      string
	Quantity  int64
	Amount    int64
}

type RepeatGuest struct {
	UserID       string
	Name         string
	BookingCount int64
}

type Occupancy struct {
	HotelID          string
	Name             string
	OccupiedNights   int64
	AvailableNights  int64
	OccupancyPercent float64
	Rank             int64
}

type RevenueMonth struct {
	Month        time.Time
	BookingCount int64
	Amount       int64
	AmountChange *int64
}
