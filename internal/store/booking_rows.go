package store

import (
	"context"
	"time"

	"hotelbooking/internal/domain"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgtype"
)

type bookingQuerier interface {
	Query(context.Context, string, ...any) (pgx.Rows, error)
}

type bookingSummaryRow struct {
	ID            pgtype.UUID
	UserID        pgtype.UUID
	Status        domain.BookingStatus
	CreatedAt     time.Time
	PaymentID     pgtype.UUID
	Amount        pgtype.Int8
	PaymentStatus pgtype.Text
	PaidAt        pgtype.Timestamptz
}

func (r bookingSummaryRow) summary() domain.BookingSummary {
	summary := domain.BookingSummary{
		ID: r.ID.String(), UserID: r.UserID.String(), Status: r.Status, CreatedAt: r.CreatedAt,
	}
	if r.PaymentID.Valid {
		summary.Payment = &domain.Payment{
			ID: r.PaymentID.String(), Amount: r.Amount.Int64,
			Status: domain.PaymentStatus(r.PaymentStatus.String),
			PaidAt: optional(r.PaidAt.Time, r.PaidAt.Valid),
		}
	}
	return summary
}

func collectBookings(rows pgx.Rows, err error) ([]domain.BookingSummary, error) {
	records, err := collect[bookingSummaryRow](rows, err)
	if err != nil {
		return nil, err
	}
	bookings := make([]domain.BookingSummary, len(records))
	for i, record := range records {
		bookings[i] = record.summary()
	}
	return bookings, nil
}

type bookingDetailRow struct {
	bookingSummaryRow
	BookingRoomID pgtype.UUID
	RoomID        pgtype.UUID
	HotelID       pgtype.UUID
	Number        pgtype.Int4
	DateFrom      pgtype.Date
	DateTo        pgtype.Date
	NightlyPrice  pgtype.Int8
	StayStatus    pgtype.Text
	CheckedInAt   pgtype.Timestamptz
	CheckedOutAt  pgtype.Timestamptz
	ServiceID     pgtype.UUID
	Name          pgtype.Text
	Quantity      pgtype.Int4
	UnitPrice     pgtype.Int8
}

func readBooking(ctx context.Context, db bookingQuerier, id string) (domain.Booking, error) {
	rows, err := collect[bookingDetailRow](db.Query(ctx, bookingDetailsSQL, pgx.StrictNamedArgs{"booking_id": id}))
	if err != nil {
		return domain.Booking{}, err
	}
	if len(rows) == 0 {
		return domain.Booking{}, translate(pgx.ErrNoRows)
	}

	booking := domain.Booking{BookingSummary: rows[0].summary()}
	// благодаря сортировке услуги одного проживания идут подряд
	var room *domain.BookedRoom
	for _, row := range rows {
		if !row.BookingRoomID.Valid {
			continue
		}
		bookingRoomID := row.BookingRoomID.String()
		if room == nil || room.ID != bookingRoomID {
			booking.Rooms = append(booking.Rooms, domain.BookedRoom{
				ID:           bookingRoomID,
				RoomID:       row.RoomID.String(),
				HotelID:      row.HotelID.String(),
				Number:       row.Number.Int32,
				DateFrom:     row.DateFrom.Time,
				DateTo:       row.DateTo.Time,
				NightlyPrice: optional(row.NightlyPrice.Int64, row.NightlyPrice.Valid),
				Status:       domain.StayStatus(row.StayStatus.String),
				CheckedInAt:  optional(row.CheckedInAt.Time, row.CheckedInAt.Valid),
				CheckedOutAt: optional(row.CheckedOutAt.Time, row.CheckedOutAt.Valid),
			})
			room = &booking.Rooms[len(booking.Rooms)-1]
		}
		if row.ServiceID.Valid {
			room.Services = append(room.Services, domain.BookedService{
				ServiceID: row.ServiceID.String(), Name: row.Name.String,
				Quantity: row.Quantity.Int32, UnitPrice: row.UnitPrice.Int64,
			})
		}
	}
	return booking, nil
}
