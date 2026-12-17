package domain

import "time"

type Room struct {
	ID         string
	HotelID    string
	RoomTypeID string
	Number     int32
}

type CreateRoom struct {
	HotelID    string
	RoomTypeID string
	Number     int32
}

type RoomFilter struct {
	ListOptions
	HotelID    string
	RoomTypeID string
}

type RoomStay struct {
	RoomID   string
	DateFrom time.Time
	DateTo   time.Time
	Services []ServiceRequest
}

type StayStatus string

const (
	StayNotCheckedIn StayStatus = "not_checked_in"
	StayCheckedIn    StayStatus = "checked_in"
	StayCheckedOut   StayStatus = "checked_out"
)

type StayAction string

const (
	CheckIn  StayAction = "check-in"
	CheckOut StayAction = "check-out"
)

type BookedRoom struct {
	ID           string
	RoomID       string
	HotelID      string
	Number       int32
	DateFrom     time.Time
	DateTo       time.Time
	NightlyPrice *int64
	Status       StayStatus
	CheckedInAt  *time.Time
	CheckedOutAt *time.Time
	Services     []BookedService
}

type AvailableRoom struct {
	ID         string
	HotelID    string
	RoomTypeID string
	Number     int32
	Capacity   int32
	BasePrice  int64
}

type Availability struct {
	Page
	HotelID string
	Start   time.Time
	End     time.Time
}
