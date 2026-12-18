package main

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"hotelbooking/internal/api"
	"hotelbooking/internal/service/booking"
	"hotelbooking/internal/service/hotel"
	"hotelbooking/internal/service/report"
	"hotelbooking/internal/service/room"
	"hotelbooking/internal/service/user"
	"hotelbooking/internal/store"
)

func main() {
	logger := slog.New(slog.NewJSONHandler(os.Stderr, nil))
	if err := run(logger); err != nil {
		logger.Error("server stopped", "error", err)
		os.Exit(1)
	}
}

func run(logger *slog.Logger) error {
	ctx, cancel := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer cancel()

	db, err := store.NewPool(ctx, "")
	if err != nil {
		return fmt.Errorf("configure PostgreSQL: %w", err)
	}
	defer db.Close()

	spec, err := os.ReadFile(envOr("OPENAPI_FILE", "openapi.yaml"))
	if err != nil {
		return fmt.Errorf("load OpenAPI contract: %w", err)
	}

	data := store.New(db)
	handlers := api.Implementation{
		Bookings: booking.New(data),
		Users:    user.New(data),
		Rooms:    room.New(data),
		Hotels:   hotel.New(data),
		Reports:  report.New(data),
		Ping:     data.Ping,
		Log:      logger,
	}
	swagger := http.FileServer(http.Dir(envOr("SWAGGER_DIR", "swagger-ui")))
	server := &http.Server{
		Addr:              envOr("HTTP_ADDR", ":8080"),
		Handler:           handlers.Handler(spec, swagger),
		ReadHeaderTimeout: 5 * time.Second,
		ReadTimeout:       15 * time.Second,
		WriteTimeout:      30 * time.Second,
		IdleTimeout:       time.Minute,
	}
	done := make(chan error, 1)
	go func() {
		logger.Info("listening", "addr", server.Addr)
		done <- server.ListenAndServe()
	}()

	select {
	case err := <-done:
		if !errors.Is(err, http.ErrServerClosed) {
			return err
		}
		return nil
	case <-ctx.Done():
		shutdown, cancel := context.WithTimeout(context.Background(), 10*time.Second)
		defer cancel()
		if err := server.Shutdown(shutdown); err != nil {
			_ = server.Close()
			return err
		}
		return nil
	}
}

func envOr(key, fallback string) string {
	if value := os.Getenv(key); value != "" {
		return value
	}
	return fallback
}
