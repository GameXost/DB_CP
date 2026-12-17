package api

import (
	"encoding/json/v2"
	"fmt"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"os"
	"strings"
	"testing"

	"hotelbooking/internal/api/mapper"
	"hotelbooking/internal/service"
	"hotelbooking/internal/store"

	"github.com/jackc/pgx/v5"
)

// номер и услуги из scripts/demo.sql
const bookingJSON = `{"user_id":"%s","rooms":[{
	"room_id":"40000000-0000-4000-8000-000000000001",
	"date_from":"2030-06-10","date_to":"2030-06-12",
	"services":[
		{"service_id":"50000000-0000-4000-8000-000000000001"},
		{"service_id":"50000000-0000-4000-8000-000000000002","quantity":1}
	]
}]}`

func request(h http.Handler, method, path, body string) *httptest.ResponseRecorder {
	r := httptest.NewRequest(method, path, strings.NewReader(body))
	r.Header.Set("Content-Type", "application/json")
	w := httptest.NewRecorder()
	h.ServeHTTP(w, r)
	return w
}

func call(t *testing.T, h http.Handler, method, path, body string, status int, out any) {
	t.Helper()
	w := request(h, method, path, body)
	if w.Code != status {
		t.Fatalf("%s %s: got %d, want %d, %s", method, path, w.Code, status, w.Body)
	}
	if out != nil {
		if err := json.Unmarshal(w.Body.Bytes(), out); err != nil {
			t.Fatal(err)
		}
	}
}

func TestInvalidBooking(t *testing.T) {
	h := New(nil, slog.New(slog.DiscardHandler), nil, http.NotFoundHandler())
	body := fmt.Sprintf(bookingJSON, "10000000-0000-4000-8000-000000000001")
	for _, invalid := range []string{`{"rooms":`, `{}`, strings.Replace(body, "2030-06-12", "2030-06-09", 1)} {
		call(t, h, "POST", "/bookings", invalid, 400, nil)
	}
}

func TestInvalidPhone(t *testing.T) {
	h := New(nil, slog.New(slog.DiscardHandler), nil, http.NotFoundHandler())
	for _, phone := range []string{"abc", "123456", "+1234567890123456", "12+345678"} {
		body := fmt.Sprintf(`{"name":"Guest","phone":%q}`, phone)
		call(t, h, "POST", "/users", body, 400, nil)
		call(t, h, "PATCH", "/users/10000000-0000-4000-8000-000000000001", body, 400, nil)
	}
}

func TestPostgreSQLAPI(t *testing.T) {
	appURL, adminURL := os.Getenv("HOTEL_TEST_DATABASE_URL"), os.Getenv("HOTEL_TEST_ADMIN_URL")
	if appURL == "" || adminURL == "" {
		t.Skip("sh scripts/test.sh")
	}
	ctx := t.Context()
	admin, err := pgx.Connect(ctx, adminURL)
	if err != nil {
		t.Fatal(err)
	}
	defer admin.Close(ctx)
	exec := func(t *testing.T, query string, args ...any) {
		t.Helper()
		if _, err := admin.Exec(ctx, query, args...); err != nil {
			t.Fatal(err)
		}
	}

	newAPI := func() http.Handler {
		pool, err := store.NewPool(ctx, appURL)
		if err != nil {
			t.Fatal(err)
		}
		t.Cleanup(pool.Close)
		return New(service.New(store.New(pool)), slog.New(slog.DiscardHandler), nil, http.NotFoundHandler())
	}
	h, second := newAPI(), newAPI()

	var user, saved mapper.UserResponse
	call(t, h, "POST", "/users", `{"name":"Guest","phone":"1234567"}`, 201, &user)
	userPath := "/users/" + user.ID
	defer func() {
		exec(t, "DELETE FROM bookings WHERE user_id = @id", pgx.StrictNamedArgs{"id": user.ID})
		call(t, h, "DELETE", userPath, "", 204, nil)
		call(t, h, "GET", userPath, "", 404, nil)
	}()
	call(t, h, "PATCH", userPath, `{"name":"Updated"}`, 200, nil)
	call(t, second, "GET", userPath, "", 200, &saved)
	if saved.Name != "Updated" || saved.Phone == nil || *saved.Phone != "1234567" {
		t.Fatalf("guest after update: %+v", saved)
	}
	call(t, h, "PATCH", userPath, `{"phone":"+123456789012345"}`, 200, nil)
	call(t, h, "PATCH", userPath, `{"phone":null}`, 200, &saved)
	if saved.Phone != nil {
		t.Fatal("phone was not cleared")
	}
	body := fmt.Sprintf(bookingJSON, user.ID)

	t.Run("room CRUD and integrity", func(t *testing.T) {
		const input = `{"hotel_id":"20000000-0000-4000-8000-000000000001",
			"room_type_id":"30000000-0000-4000-8000-000000000001","number":103}`
		var room, updated mapper.RoomResponse
		call(t, h, "POST", "/rooms", input, 201, &room)
		path := "/rooms/" + room.ID
		defer call(t, h, "DELETE", path, "", 204, nil)
		call(t, h, "POST", "/rooms", input, 409, nil)
		call(t, h, "PATCH", path, `{"number":104}`, 200, nil)
		call(t, second, "GET", path, "", 200, &updated)
		if updated.Number != 104 || updated.RoomTypeID != room.RoomTypeID {
			t.Fatalf("room after update: %+v", updated)
		}
		// услуга чужого отеля и второй план питания
		for _, id := range []string{"50000000-0000-4000-8000-000000000004", "50000000-0000-4000-8000-000000000003"} {
			bad := strings.Replace(body, "50000000-0000-4000-8000-000000000002", id, 1)
			call(t, h, "POST", "/bookings", bad, 400, nil)
		}
		mixed := fmt.Sprintf(`{"user_id":"%s","rooms":[
			{"room_id":"40000000-0000-4000-8000-000000000001","date_from":"2030-06-10","date_to":"2030-06-12"},
			{"room_id":"40000000-0000-4000-8000-000000000003","date_from":"2030-06-11","date_to":"2030-06-12"}
		]}`, user.ID)
		call(t, h, "POST", "/bookings", mixed, 400, nil)
	})

	t.Run("payment rollback", func(t *testing.T) {
		exec(t, `
			CREATE FUNCTION test_payment_failure() RETURNS trigger LANGUAGE plpgsql AS $$
			BEGIN RAISE EXCEPTION 'payment failed'; END $$;
			CREATE TRIGGER test_payment_failure BEFORE INSERT ON payments
			FOR EACH ROW WHEN (NEW.amount = 1010000) EXECUTE FUNCTION test_payment_failure()`)
		defer exec(t, "DROP TRIGGER test_payment_failure ON payments; DROP FUNCTION test_payment_failure()")
		call(t, h, "POST", "/bookings", body, 500, nil)
		var rows []mapper.BookingSummaryResponse
		call(t, h, "GET", "/bookings?user_id="+user.ID, "", 200, &rows)
		if len(rows) != 0 {
			t.Fatal("booking survived a failed payment insert")
		}
	})

	t.Run("booking, payment and reports", func(t *testing.T) {
		var booking, failed, paid mapper.BookingResponse
		call(t, h, "POST", "/bookings", body, 201, &booking)
		if booking.Status != "pending" || booking.Payment == nil || booking.Payment.Amount != 1010000 {
			t.Fatalf("unexpected booking: %+v", booking)
		}
		path := "/bookings/" + booking.ID
		call(t, h, "POST", path+"/pay", `{"result":"failed"}`, 200, &failed)
		if failed.Status != "pending" || failed.Payment == nil || failed.Payment.Status != "failed" {
			t.Fatalf("failed payment: %+v", failed)
		}
		call(t, h, "POST", path+"/pay", "", 200, &paid)
		if paid.Status != "confirmed" || paid.Payment == nil || paid.Payment.Status != "paid" || paid.Payment.ID != booking.Payment.ID {
			t.Fatalf("payment retry: %+v", paid)
		}
		call(t, h, "POST", path+"/cancel", "", 409, nil)

		const period = "?date_from=2030-06-10&date_to=2030-06-12"
		var arrivals []mapper.ArrivalResponse
		var sales []mapper.ServiceSaleResponse
		var occupancy []mapper.OccupancyResponse
		call(t, h, "GET", "/reports/arrivals"+period, "", 200, &arrivals)
		call(t, h, "GET", "/reports/service-sales"+period, "", 200, &sales)
		call(t, h, "GET", "/reports/occupancy"+period, "", 200, &occupancy)
		if len(arrivals) != 1 || arrivals[0].BookingID != booking.ID {
			t.Fatalf("arrivals: %+v", arrivals)
		}
		if len(sales) != 2 || sales[0].Amount != 160000 || sales[1].Amount != 50000 {
			t.Fatalf("sales: %+v", sales)
		}
		if len(occupancy) == 0 || occupancy[0].HotelID != arrivals[0].HotelID || occupancy[0].OccupancyPercent != 50 {
			t.Fatalf("occupancy: %+v", occupancy)
		}
		call(t, h, "POST", path+"/refund", "", 200, nil)
	})

	t.Run("concurrent requests", func(t *testing.T) {
		race := func(left, right, body string, want int) {
			t.Helper()
			replies := make(chan int, 2)
			go func() { replies <- request(h, "POST", left, body).Code }()
			go func() { replies <- request(second, "POST", right, body).Code }()
			a, b := <-replies, <-replies
			if min(a, b) != want || max(a, b) != 409 {
				t.Fatalf("%s vs %s: got %d and %d", left, right, a, b)
			}
		}
		race("/bookings", "/bookings", body, 201)
		var pending []mapper.BookingSummaryResponse
		call(t, h, "GET", "/bookings?status=pending&user_id="+user.ID, "", 200, &pending)
		if len(pending) != 1 {
			t.Fatalf("expected one pending booking: %+v", pending)
		}
		path := "/bookings/" + pending[0].ID
		race(path+"/pay", path+"/cancel", "", 200)
		var result mapper.BookingResponse
		call(t, h, "GET", path, "", 200, &result)
		if result.Payment == nil || !(result.Status == "confirmed" && result.Payment.Status == "paid" ||
			result.Status == "cancelled" && result.Payment.Status == "pending") {
			t.Fatalf("inconsistent booking: %+v", result)
		}
	})
}
