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
	"hotelbooking/internal/domain"
	"hotelbooking/internal/service/booking"
	"hotelbooking/internal/service/hotel"
	"hotelbooking/internal/service/report"
	"hotelbooking/internal/service/room"
	"hotelbooking/internal/service/user"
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

func stayJSON(id string) string {
	return fmt.Sprintf(`{"booking_room_id":%q}`, id)
}

func hasStatus(b mapper.BookingResponse, booking domain.BookingStatus, payment domain.PaymentStatus) bool {
	return b.Status == booking && b.Payment != nil && b.Payment.Status == payment
}

func testHandler(i Implementation) http.Handler {
	i.Log = slog.New(slog.DiscardHandler)
	return i.Handler(nil, http.NotFoundHandler())
}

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
	h := testHandler(Implementation{})
	body := fmt.Sprintf(bookingJSON, "10000000-0000-4000-8000-000000000001")
	for _, invalid := range []string{`{"rooms":`, `{}`, strings.Replace(body, "2030-06-12", "2030-06-09", 1)} {
		call(t, h, "POST", "/bookings", invalid, 400, nil)
	}
}

func TestInvalidPhone(t *testing.T) {
	h := testHandler(Implementation{})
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
		data := store.New(pool)
		return testHandler(Implementation{
			Bookings: booking.New(data),
			Users:    user.New(data),
			Rooms:    room.New(data),
			Hotels:   hotel.New(data),
			Reports:  report.New(data),
			Ping:     data.Ping,
		})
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

	t.Run("two rooms, one booking and payment", func(t *testing.T) {
		const total = 1410000
		const pair = `{"user_id":"%s","rooms":[
			{"room_id":"40000000-0000-4000-8000-000000000001","date_from":"2031-06-10","date_to":"2031-06-12",
			 "services":[{"service_id":"50000000-0000-4000-8000-000000000001"},{"service_id":"50000000-0000-4000-8000-000000000002","quantity":1}]},
			{"room_id":"%s","date_from":"2031-06-11","date_to":"2031-06-12"}
		]}`
		mixed := fmt.Sprintf(pair, user.ID, "40000000-0000-4000-8000-000000000003")
		call(t, h, "POST", "/bookings", mixed, 400, nil)

		input := fmt.Sprintf(pair, user.ID, "40000000-0000-4000-8000-000000000002")
		var created, read mapper.BookingResponse
		call(t, h, "POST", "/bookings", input, 201, &created)
		path := "/bookings/" + created.ID
		call(t, second, "GET", path, "", 200, &read)
		if len(read.Rooms) != 2 || read.Rooms[0].Number != 101 || read.Rooms[1].Number != 102 ||
			len(read.Rooms[0].Services) != 2 || len(read.Rooms[1].Services) != 0 ||
			created.Payment == nil || read.Payment == nil || read.Payment.ID != created.Payment.ID || read.Payment.Amount != total {
			t.Fatalf("unexpected booking: %+v", read)
		}
		call(t, h, "POST", path+"/cancel", "", 200, nil)
		call(t, h, "DELETE", userPath, "", 409, nil)

		var current mapper.BookingResponse
		call(t, h, "POST", "/bookings", input, 201, &current)
		path = "/bookings/" + current.ID
		first := stayJSON(current.Rooms[0].ID)
		last := stayJSON(current.Rooms[1].ID)
		foreign := stayJSON(created.Rooms[0].ID)
		call(t, h, "POST", path+"/check-in", first, 409, nil)
		call(t, h, "POST", path+"/pay", "", 200, nil)
		call(t, h, "POST", path+"/check-in", "", 400, nil)
		call(t, h, "POST", path+"/check-in", stayJSON("bad"), 400, nil)
		call(t, h, "POST", path+"/check-in", foreign, 404, nil)
		call(t, h, "POST", path+"/check-out", first, 409, nil)
		call(t, h, "POST", path+"/check-in", first, 200, &current)
		if current.Status != domain.BookingConfirmed || current.Rooms[0].Status != domain.StayCheckedIn ||
			current.Rooms[0].CheckedInAt == nil || current.Rooms[1].Status != domain.StayNotCheckedIn {
			t.Fatalf("unexpected check-in: %+v", current)
		}
		call(t, h, "POST", path+"/check-in", first, 409, nil)
		call(t, h, "POST", path+"/refund", "", 409, nil)
		call(t, h, "POST", path+"/check-out", first, 200, &current)
		if current.Status != domain.BookingConfirmed || current.Rooms[0].Status != domain.StayCheckedOut ||
			current.Rooms[0].CheckedOutAt == nil || current.Rooms[1].CheckedInAt != nil {
			t.Fatalf("premature completion: %+v", current)
		}
		call(t, second, "POST", path+"/refund", "", 409, nil)
		var arrivals []mapper.ArrivalResponse
		call(t, h, "GET", "/reports/arrivals?date_from=2031-06-10&date_to=2031-06-12", "", 200, &arrivals)
		if len(arrivals) != 2 || arrivals[0].BookingRoomID != current.Rooms[0].ID ||
			arrivals[0].StayStatus != current.Rooms[0].Status || arrivals[1].BookingRoomID != current.Rooms[1].ID ||
			arrivals[1].StayStatus != domain.StayNotCheckedIn {
			t.Fatalf("arrivals after first departure: %+v", arrivals)
		}
		call(t, second, "POST", path+"/check-in", last, 200, nil)
		call(t, second, "POST", path+"/check-out", last, 200, &current)
		if !hasStatus(current, domain.BookingCompleted, domain.PaymentPaid) ||
			current.Rooms[1].Status != domain.StayCheckedOut || current.Payment.Amount != total {
			t.Fatalf("unexpected completion: %+v", current)
		}
		call(t, h, "POST", path+"/check-out", last, 409, nil)
	})

	t.Run("same room on separate dates", func(t *testing.T) {
		const repeated = `{"user_id":"%s","rooms":[
			{"room_id":"40000000-0000-4000-8000-000000000001","date_from":"2032-06-10","date_to":"2032-06-12"},
			{"room_id":"40000000-0000-4000-8000-000000000001","date_from":"%s","date_to":"2032-06-14"}
		]}`
		call(t, h, "POST", "/bookings", fmt.Sprintf(repeated, user.ID, "2032-06-11"), 409, nil)
		var b mapper.BookingResponse
		call(t, h, "POST", "/bookings", fmt.Sprintf(repeated, user.ID, "2032-06-12"), 201, &b)
		if len(b.Rooms) != 2 || b.Rooms[0].ID == b.Rooms[1].ID || b.Payment.Amount != 1600000 {
			t.Fatalf("unexpected stays: %+v", b)
		}
		path := "/bookings/" + b.ID
		first := stayJSON(b.Rooms[0].ID)
		call(t, h, "POST", path+"/pay", "", 200, nil)
		call(t, h, "POST", path+"/check-in", first, 200, nil)
		var other mapper.BookingResponse
		call(t, h, "POST", "/bookings", strings.ReplaceAll(body, "2030-", "2033-"), 201, &other)
		next := "/bookings/" + other.ID
		call(t, second, "POST", next+"/pay", "", 200, nil)
		call(t, second, "POST", next+"/check-in", "", 409, nil)
		call(t, h, "POST", path+"/check-out", first, 200, nil)
		call(t, second, "POST", next+"/check-in", "", 200, nil)
		call(t, second, "POST", next+"/check-out", "", 200, nil)
	})

	t.Run("booking, payment and reports", func(t *testing.T) {
		var booking, failed, paid mapper.BookingResponse
		call(t, h, "POST", "/bookings", body, 201, &booking)
		if !hasStatus(booking, domain.BookingPending, domain.PaymentPending) || booking.Payment.Amount != 1010000 {
			t.Fatalf("unexpected booking: %+v", booking)
		}
		path := "/bookings/" + booking.ID
		call(t, h, "POST", path+"/pay", `{"result":"failed"}`, 200, &failed)
		if !hasStatus(failed, domain.BookingPending, domain.PaymentFailed) {
			t.Fatalf("failed payment: %+v", failed)
		}
		call(t, h, "POST", path+"/pay", "", 200, &paid)
		if !hasStatus(paid, domain.BookingConfirmed, domain.PaymentPaid) || paid.Payment.ID != booking.Payment.ID {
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
		var refunded mapper.BookingResponse
		call(t, h, "POST", path+"/refund", "", 200, &refunded)
		if !hasStatus(refunded, domain.BookingCancelled, domain.PaymentRefunded) {
			t.Fatalf("unexpected refund: %+v", refunded)
		}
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
		if !hasStatus(result, domain.BookingConfirmed, domain.PaymentPaid) &&
			!hasStatus(result, domain.BookingCancelled, domain.PaymentPending) {
			t.Fatalf("inconsistent booking: %+v", result)
		}
	})
}
