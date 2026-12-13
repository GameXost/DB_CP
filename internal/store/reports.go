package store

import (
	"context"
	_ "embed"

	"hotelbooking/internal/domain"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgtype"
)

//go:embed queries/arrivals.sql
var arrivalsSQL string

//go:embed queries/pending.sql
var pendingSQL string

//go:embed queries/service-sales.sql
var serviceSalesSQL string

//go:embed queries/repeat-guests.sql
var repeatGuestsSQL string

//go:embed queries/occupancy.sql
var occupancySQL string

//go:embed queries/monthly-revenue.sql
var monthlyRevenueSQL string

func (s *Store) Arrivals(ctx context.Context, period domain.ReportPeriod) ([]domain.Arrival, error) {
	return collect[domain.Arrival](s.pool.Query(ctx, arrivalsSQL, reportPeriodArgs(period)))
}

func (s *Store) PendingBookings(ctx context.Context, page domain.Page) ([]domain.PendingBooking, error) {
	rows, err := s.pool.Query(ctx, pendingSQL, reportPageArgs(page))
	return scanRows(rows, err, scanPendingBooking)
}

func scanPendingBooking(row pgx.Row) (domain.PendingBooking, error) {
	var booking domain.PendingBooking
	var amount pgtype.Int8
	var arrival pgtype.Date
	err := row.Scan(&booking.BookingID, &booking.UserID, &amount, &arrival)
	booking.Amount = optional(amount.Int64, amount.Valid)
	booking.FirstArrival = optional(arrival.Time, arrival.Valid)
	return booking, err
}

func (s *Store) ServiceSales(ctx context.Context, period domain.ReportPeriod) ([]domain.ServiceSale, error) {
	return collect[domain.ServiceSale](s.pool.Query(ctx, serviceSalesSQL, reportPeriodArgs(period)))
}

func (s *Store) RepeatGuests(ctx context.Context, page domain.Page) ([]domain.RepeatGuest, error) {
	return collect[domain.RepeatGuest](s.pool.Query(ctx, repeatGuestsSQL, reportPageArgs(page)))
}

func (s *Store) HotelOccupancy(ctx context.Context, period domain.ReportPeriod) ([]domain.Occupancy, error) {
	return collect[domain.Occupancy](s.pool.Query(ctx, occupancySQL, reportPeriodArgs(period)))
}

func (s *Store) MonthlyRevenue(ctx context.Context, page domain.Page) ([]domain.RevenueMonth, error) {
	rows, err := s.pool.Query(ctx, monthlyRevenueSQL, reportPageArgs(page))
	return scanRows(rows, err, scanRevenueMonth)
}

func scanRevenueMonth(row pgx.Row) (domain.RevenueMonth, error) {
	var month domain.RevenueMonth
	var change pgtype.Int8
	err := row.Scan(&month.Month, &month.BookingCount, &month.Amount, &change)
	month.AmountChange = optional(change.Int64, change.Valid)
	return month, err
}

func reportPageArgs(page domain.Page) pgx.StrictNamedArgs {
	return pgx.StrictNamedArgs{"limit": page.Limit, "offset": page.Offset}
}

func reportPeriodArgs(period domain.ReportPeriod) pgx.StrictNamedArgs {
	return pgx.StrictNamedArgs{
		"date_from": period.From, "date_to": period.To,
		"limit": period.Limit, "offset": period.Offset,
	}
}
