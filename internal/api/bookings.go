package api

import (
	"encoding/json/jsontext"
	"encoding/json/v2"
	"errors"
	"net/http"

	"hotelbooking/internal/api/mapper"
	"hotelbooking/internal/domain"
)

// услуги и количество можно пропустить, но null в брони не допускается
var rejectBookingNulls = json.WithUnmarshalers(json.UnmarshalFromFunc(func(d *jsontext.Decoder, _ any) error {
	if d.PeekKind() == 'n' {
		return errors.New("null in booking")
	}
	return errors.ErrUnsupported
}))

func (i *Implementation) createBooking(w http.ResponseWriter, r *http.Request) {
	var body mapper.CreateBookingRequest
	if !decodeBody(w, r, &body, rejectBookingNulls) {
		return
	}
	input, err := body.ToDomain()
	if err != nil {
		i.operationError(w, r, err)
		return
	}
	result, err := i.Bookings.CreateBooking(r.Context(), input)
	i.writeResult(w, r, http.StatusCreated, mapper.Booking(result), err)
}

func (i *Implementation) getBooking(w http.ResponseWriter, r *http.Request) {
	id, ok := pathID(w, r)
	if !ok {
		return
	}
	result, err := i.Bookings.GetBooking(r.Context(), id)
	i.writeResult(w, r, http.StatusOK, mapper.Booking(result), err)
}

func (i *Implementation) transitionBooking(action domain.BookingAction) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		id, ok := pathID(w, r)
		if !ok {
			return
		}
		requested, ok := readBookingAction(w, r, action)
		if !ok {
			return
		}
		result, err := i.Bookings.TransitionBooking(r.Context(), id, requested)
		i.writeResult(w, r, http.StatusOK, mapper.Booking(result), err)
	}
}

func (i *Implementation) transitionStay(action domain.StayAction) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		id, ok := pathID(w, r)
		if !ok {
			return
		}
		body, ok := readBody(w, r)
		if !ok {
			return
		}
		var input mapper.StayRequest
		if len(body) > 0 {
			if !decodeJSON(w, body, &input) {
				return
			}
			if !domain.ValidID(input.BookingRoomID) {
				fail(w, http.StatusBadRequest, "booking_room_id must be a UUID")
				return
			}
		}
		result, err := i.Bookings.TransitionStay(r.Context(), id, input.BookingRoomID, action)
		i.writeResult(w, r, http.StatusOK, mapper.Booking(result), err)
	}
}

func readBookingAction(w http.ResponseWriter, r *http.Request, action domain.BookingAction) (domain.BookingAction, bool) {
	body, ok := readBody(w, r)
	if !ok || len(body) == 0 {
		return action, ok
	}
	if action != domain.Pay {
		fail(w, http.StatusBadRequest, "This action takes no request body")
		return "", false
	}
	var input mapper.PaymentRequest
	if !decodeJSON(w, body, &input) {
		return "", false
	}
	requested, ok := input.Action()
	if !ok {
		fail(w, http.StatusBadRequest, "Payment result must be paid or failed")
	}
	return requested, ok
}

func (i *Implementation) listBookings(w http.ResponseWriter, r *http.Request) {
	page, ok := pagination(w, r)
	if !ok {
		return
	}
	q := r.Form
	userID, status, sort := q.Get("user_id"), domain.BookingStatus(q.Get("status")), q.Get("sort")
	if userID != "" && !domain.ValidID(userID) {
		fail(w, http.StatusBadRequest, "user_id must be a UUID")
		return
	}
	if status != "" && !status.Valid() {
		fail(w, http.StatusBadRequest, "Invalid booking status")
		return
	}
	switch sort {
	case "", "id", "-id", "status", "-status":
	default:
		fail(w, http.StatusBadRequest, "Unsupported sort field")
		return
	}
	rows, err := i.Bookings.ListBookings(r.Context(), domain.BookingFilter{
		Page: page, UserID: userID, Status: status, Sort: sort,
	})
	i.writeResult(w, r, http.StatusOK, mapper.Slice(rows, mapper.BookingSummary), err)
}

func (i *Implementation) availableRooms(w http.ResponseWriter, r *http.Request) {
	page, ok := pagination(w, r)
	if !ok {
		return
	}
	from, to, ok := dateRange(r.Form)
	hotel := r.Form.Get("hotel_id")
	if !ok || (hotel != "" && !domain.ValidID(hotel)) {
		fail(w, http.StatusBadRequest, "Use a valid hotel UUID and dates with date_to after date_from")
		return
	}
	rows, err := i.Bookings.AvailableRooms(r.Context(), domain.Availability{
		Page: page, HotelID: hotel, Start: from, End: to,
	})
	i.writeResult(w, r, http.StatusOK, mapper.Slice(rows, mapper.AvailableRoom), err)
}
