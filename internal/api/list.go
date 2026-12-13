package api

import (
	"fmt"
	"net/http"
	"net/url"
	"slices"
	"strconv"
	"strings"
	"time"

	"hotelbooking/internal/domain"
)

func listOptions(w http.ResponseWriter, r *http.Request, fields ...string) (domain.ListOptions, bool) {
	page, ok := pagination(w, r)
	if !ok {
		return domain.ListOptions{}, false
	}
	q := r.Form
	sort, descending := strings.CutPrefix(q.Get("sort"), "-")
	if sort == "" && !descending {
		sort = "id"
	}
	if sort != "id" && !slices.Contains(fields, sort) {
		fail(w, http.StatusBadRequest, "Unsupported sort field")
		return domain.ListOptions{}, false
	}
	hotel, roomType, kind := q.Get("hotel_id"), q.Get("room_type_id"), q.Get("kind")
	search := q.Get("q")
	if (search != "" && (!slices.Contains(fields, "name") || !validText(search))) ||
		(hotel != "" && (!slices.Contains(fields, "hotel_id") || !domain.ValidID(hotel))) ||
		(roomType != "" && (!slices.Contains(fields, "room_type_id") || !domain.ValidID(roomType))) ||
		(kind != "" && (!slices.Contains(fields, "kind") || kind != "meal_plan" && kind != "extra")) {
		fail(w, http.StatusBadRequest, "Invalid or unsupported filter")
		return domain.ListOptions{}, false
	}
	return domain.ListOptions{Page: page, Sort: sort, Descending: descending}, true
}

func pagination(w http.ResponseWriter, r *http.Request) (domain.Page, bool) {
	page := domain.Page{Limit: 50}
	if err := r.ParseForm(); err != nil {
		fail(w, http.StatusBadRequest, "Invalid query parameters")
		return domain.Page{}, false
	}
	for _, param := range []struct {
		name  string
		value *int
		min   int
		max   int
	}{{"limit", &page.Limit, 1, 100}, {"offset", &page.Offset, 0, 2147483647}} {
		if raw := r.Form.Get(param.name); raw != "" {
			n, err := strconv.Atoi(raw)
			if err != nil || n < param.min || n > param.max {
				fail(w, http.StatusBadRequest, fmt.Sprintf("%s must be between %d and %d", param.name, param.min, param.max))
				return domain.Page{}, false
			}
			*param.value = n
		}
	}
	return page, true
}

func dateRange(q url.Values) (time.Time, time.Time, bool) {
	from, fromErr := domain.ParseDate(q.Get("date_from"))
	to, toErr := domain.ParseDate(q.Get("date_to"))
	return from, to, fromErr == nil && toErr == nil && to.After(from)
}
