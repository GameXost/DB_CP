package domain

import "time"

type BookingStatus string

const (
	BookingPending   BookingStatus = "pending"
	BookingConfirmed BookingStatus = "confirmed"
	BookingCheckedIn BookingStatus = "checked_in"
	BookingCompleted BookingStatus = "completed"
	BookingCancelled BookingStatus = "cancelled"
)

func (status BookingStatus) Valid() bool {
	switch status {
	case BookingPending, BookingConfirmed, BookingCheckedIn, BookingCompleted, BookingCancelled:
		return true
	default:
		return false
	}
}

type BookingAction string

const (
	Pay         BookingAction = "pay"
	FailPayment BookingAction = "fail"
	Cancel      BookingAction = "cancel"
	Refund      BookingAction = "refund"
	CheckIn     BookingAction = "check-in"
	CheckOut    BookingAction = "check-out"
)

type BookingSummary struct {
	ID        string
	UserID    string
	Status    BookingStatus
	CreatedAt time.Time
	Payment   *Payment
}

type Booking struct {
	BookingSummary
	Rooms []BookedRoom
}

type BookingFilter struct {
	Page
	UserID string
	Status BookingStatus
	Sort   string
}

type CreateBooking struct {
	UserID string
	Rooms  []RoomStay
}

func (input CreateBooking) Validate() error {
	if !ValidID(input.UserID) || len(input.Rooms) == 0 {
		return &Problem{Invalid, "A guest UUID and at least one room are required"}
	}
	for _, room := range input.Rooms {
		if !ValidID(room.RoomID) || room.DateFrom.IsZero() || !room.DateTo.After(room.DateFrom) {
			return &Problem{Invalid, "Each room needs a UUID and a valid stay with date_to after date_from"}
		}
		for _, service := range room.Services {
			if !ValidID(service.ServiceID) || (service.Quantity != nil && *service.Quantity <= 0) {
				return &Problem{Invalid, "Each service needs a UUID and any supplied quantity must be positive"}
			}
		}
	}
	return nil
}
