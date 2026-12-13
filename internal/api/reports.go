package api

import (
	"net/http"

	"hotelbooking/internal/api/mapper"
	"hotelbooking/internal/domain"

	"github.com/go-chi/chi/v5"
)

func (i *Implementation) registerReports(r chi.Router) {
	r.Route("/reports", func(r chi.Router) {
		r.Get("/arrivals", i.arrivals)
		r.Get("/pending", i.pendingBookings)
		r.Get("/service-sales", i.serviceSales)
		r.Get("/repeat-guests", i.repeatGuests)
		r.Get("/occupancy", i.hotelOccupancy)
		r.Get("/monthly-revenue", i.monthlyRevenue)
		r.Get("/{unknown}", func(w http.ResponseWriter, _ *http.Request) {
			fail(w, http.StatusNotFound, "Report not found")
		})
	})
}

func (i *Implementation) arrivals(w http.ResponseWriter, r *http.Request) {
	period, ok := reportPeriod(w, r)
	if !ok {
		return
	}
	rows, err := i.service.Arrivals(r.Context(), period)
	i.writeResult(w, r, http.StatusOK, mapper.Slice(rows, mapper.Arrival), err)
}

func (i *Implementation) pendingBookings(w http.ResponseWriter, r *http.Request) {
	page, ok := pagination(w, r)
	if !ok {
		return
	}
	rows, err := i.service.PendingBookings(r.Context(), page)
	i.writeResult(w, r, http.StatusOK, mapper.Slice(rows, mapper.PendingBooking), err)
}

func (i *Implementation) serviceSales(w http.ResponseWriter, r *http.Request) {
	period, ok := reportPeriod(w, r)
	if !ok {
		return
	}
	rows, err := i.service.ServiceSales(r.Context(), period)
	i.writeResult(w, r, http.StatusOK, mapper.Slice(rows, mapper.ServiceSale), err)
}

func (i *Implementation) repeatGuests(w http.ResponseWriter, r *http.Request) {
	page, ok := pagination(w, r)
	if !ok {
		return
	}
	rows, err := i.service.RepeatGuests(r.Context(), page)
	i.writeResult(w, r, http.StatusOK, mapper.Slice(rows, mapper.RepeatGuest), err)
}

func (i *Implementation) hotelOccupancy(w http.ResponseWriter, r *http.Request) {
	period, ok := reportPeriod(w, r)
	if !ok {
		return
	}
	rows, err := i.service.HotelOccupancy(r.Context(), period)
	i.writeResult(w, r, http.StatusOK, mapper.Slice(rows, mapper.Occupancy), err)
}

func (i *Implementation) monthlyRevenue(w http.ResponseWriter, r *http.Request) {
	page, ok := pagination(w, r)
	if !ok {
		return
	}
	rows, err := i.service.MonthlyRevenue(r.Context(), page)
	i.writeResult(w, r, http.StatusOK, mapper.Slice(rows, mapper.RevenueMonth), err)
}

func reportPeriod(w http.ResponseWriter, r *http.Request) (domain.ReportPeriod, bool) {
	page, ok := pagination(w, r)
	if !ok {
		return domain.ReportPeriod{}, false
	}
	from, to, ok := dateRange(r.Form)
	if !ok {
		fail(w, http.StatusBadRequest, "Use a valid period with date_to after date_from")
		return domain.ReportPeriod{}, false
	}
	return domain.ReportPeriod{Page: page, From: from, To: to}, true
}
