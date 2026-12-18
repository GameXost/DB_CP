package api

import (
	"context"
	"embed"
	"encoding/json/v2"
	"errors"
	"io"
	"log/slog"
	"net/http"
	"strings"
	"time"
	"unicode/utf8"

	"hotelbooking/internal/domain"
	"hotelbooking/internal/service/booking"
	"hotelbooking/internal/service/hotel"
	"hotelbooking/internal/service/report"
	"hotelbooking/internal/service/room"
	"hotelbooking/internal/service/user"

	"github.com/go-chi/chi/v5"
	"github.com/go-chi/chi/v5/middleware"
)

type Implementation struct {
	Bookings *booking.Service
	Users    *user.Service
	Rooms    *room.Service
	Hotels   *hotel.Service
	Reports  *report.Service
	Ping     func(context.Context) error
	Log      *slog.Logger
}

type errorResponse struct {
	Error string `json:"error"`
}

//go:embed guest.html web
var guestUI embed.FS

func (i *Implementation) Handler(openAPI []byte, swagger http.Handler) http.Handler {
	r := chi.NewRouter()
	r.Use(middleware.RequestID, i.logRequest, middleware.Recoverer)
	r.NotFound(func(w http.ResponseWriter, _ *http.Request) {
		fail(w, http.StatusNotFound, "Route not found")
	})
	r.MethodNotAllowed(func(w http.ResponseWriter, _ *http.Request) {
		fail(w, http.StatusMethodNotAllowed, "Method not allowed")
	})
	r.Get("/", func(w http.ResponseWriter, r *http.Request) {
		http.ServeFileFS(w, r, guestUI, "guest.html")
	})
	r.Get("/web/{file}", http.FileServerFS(guestUI).ServeHTTP)
	r.Get("/healthz", i.health)
	r.Get("/openapi.yaml", func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Content-Type", "application/yaml; charset=utf-8")
		_, _ = w.Write(openAPI)
	})
	r.Get("/docs", func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Content-Type", "text/html; charset=utf-8")
		_, _ = io.WriteString(w, swaggerPage)
	})
	r.Handle("/docs/assets/*", http.StripPrefix("/docs/assets/", swagger))

	r.Route("/bookings", func(r chi.Router) {
		r.Get("/", i.listBookings)
		r.Post("/", i.createBooking)
		r.Get("/{id}", i.getBooking)
		r.Post("/{id}/pay", i.transitionBooking(domain.Pay))
		r.Post("/{id}/cancel", i.transitionBooking(domain.Cancel))
		r.Post("/{id}/refund", i.transitionBooking(domain.Refund))
		r.Post("/{id}/check-in", i.transitionStay(domain.CheckIn))
		r.Post("/{id}/check-out", i.transitionStay(domain.CheckOut))
	})

	r.Get("/users", i.listUsers)
	r.Post("/users", i.createUser)
	r.Get("/users/{id}", i.getUser)
	r.Patch("/users/{id}", i.updateUser)
	r.Delete("/users/{id}", i.deleteUser)

	r.Get("/rooms/available", i.availableRooms)
	r.Get("/rooms", i.listRooms)
	r.Post("/rooms", i.createRoom)
	r.Get("/rooms/{id}", i.getRoom)
	r.Patch("/rooms/{id}", i.updateRoom)
	r.Delete("/rooms/{id}", i.deleteRoom)

	r.Get("/hotels", i.listHotels)
	r.Get("/room-types", i.listRoomTypes)
	r.Get("/services", i.listServices)
	i.registerReports(r)
	return r
}

const swaggerPage = `<!doctype html>
<html lang="en"><head><meta charset="utf-8"><title>Hotel Booking API</title>
<link rel="stylesheet" href="/docs/assets/swagger-ui.css"></head>
<body><div id="swagger-ui"></div><script src="/docs/assets/swagger-ui-bundle.js"></script>
<script>SwaggerUIBundle({url:"/openapi.yaml",dom_id:"#swagger-ui",validatorUrl:null});</script>
</body></html>`

func (i *Implementation) logRequest(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		start := time.Now()
		writer := middleware.NewWrapResponseWriter(w, r.ProtoMajor)
		next.ServeHTTP(writer, r)
		i.Log.Info("http request", "method", r.Method, "path", r.URL.Path,
			"status", writer.Status(), "duration_ms", time.Since(start).Milliseconds(),
			"request_id", middleware.GetReqID(r.Context()))
	})
}

func (i *Implementation) health(w http.ResponseWriter, r *http.Request) {
	ctx, cancel := context.WithTimeout(r.Context(), 2*time.Second)
	defer cancel()
	if err := i.Ping(ctx); err != nil {
		fail(w, http.StatusServiceUnavailable, "Database unavailable")
		return
	}
	writeJSON(w, http.StatusOK, map[string]string{"status": "ok"})
}

func (i *Implementation) writeResult(w http.ResponseWriter, r *http.Request, status int, value any, err error) {
	if err != nil {
		i.operationError(w, r, err)
		return
	}
	if status == http.StatusNoContent {
		w.WriteHeader(status)
		return
	}
	writeJSON(w, status, value)
}

func writeJSON(w http.ResponseWriter, status int, value any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.MarshalWrite(w, value)
}

func fail(w http.ResponseWriter, status int, message string) {
	writeJSON(w, status, errorResponse{Error: message})
}

func (i *Implementation) operationError(w http.ResponseWriter, r *http.Request, err error) {
	problem, ok := errors.AsType[*domain.Problem](err)
	if !ok {
		i.internalError(w, r, err)
		return
	}
	switch problem.Kind {
	case domain.Missing:
		fail(w, http.StatusNotFound, problem.Message)
	case domain.Conflict:
		fail(w, http.StatusConflict, problem.Message)
	default:
		fail(w, http.StatusBadRequest, problem.Message)
	}
}

func (i *Implementation) internalError(w http.ResponseWriter, r *http.Request, err error) {
	i.Log.Error("request failed", "error", err, "request_id", middleware.GetReqID(r.Context()))
	fail(w, http.StatusInternalServerError, "Internal server error")
}

func readBody(w http.ResponseWriter, r *http.Request) ([]byte, bool) {
	body, err := io.ReadAll(http.MaxBytesReader(w, r.Body, 1<<20))
	if err == nil {
		return body, true
	}
	if _, ok := errors.AsType[*http.MaxBytesError](err); ok {
		fail(w, http.StatusRequestEntityTooLarge, "JSON body too large")
	} else {
		fail(w, http.StatusBadRequest, "Cannot read request body")
	}
	return nil, false
}

func decodeBody(w http.ResponseWriter, r *http.Request, value any, opts ...json.Options) bool {
	body, ok := readBody(w, r)
	return ok && decodeJSON(w, body, value, opts...)
}

func decodeJSON(w http.ResponseWriter, body []byte, value any, opts ...json.Options) bool {
	opts = append(opts, json.RejectUnknownMembers(true))
	if err := json.Unmarshal(body, value, opts...); err != nil {
		fail(w, http.StatusBadRequest, "Expected one valid JSON object")
		return false
	}
	return true
}

func validText(s string) bool {
	return utf8.ValidString(s) && !strings.ContainsRune(s, 0)
}

func pathID(w http.ResponseWriter, r *http.Request) (string, bool) {
	id := chi.URLParam(r, "id")
	if !domain.ValidID(id) {
		fail(w, http.StatusBadRequest, "id must be a UUID")
		return "", false
	}
	return id, true
}
