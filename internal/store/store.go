package store

import (
	"context"
	"errors"
	"fmt"

	"hotelbooking/internal/domain"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgtype"
	"github.com/jackc/pgx/v5/pgxpool"
)

type Store struct {
	pool *pgxpool.Pool
}

func NewPool(ctx context.Context, url string) (*pgxpool.Pool, error) {
	config, err := pgxpool.ParseConfig(url)
	if err != nil {
		return nil, err
	}
	config.AfterConnect = func(ctx context.Context, conn *pgx.Conn) error {
		// порядок полей в структурах должен совпадать с составными типами в базе
		_, err := conn.LoadTypes(ctx, []string{"_booking_room_input"})
		return err
	}
	return pgxpool.NewWithConfig(ctx, config)
}

func New(pool *pgxpool.Pool) *Store { return &Store{pool: pool} }

func (s *Store) Ping(ctx context.Context) error { return s.pool.Ping(ctx) }

func nullableString(value string) pgtype.Text {
	return pgtype.Text{String: value, Valid: value != ""}
}

func optional[T any](value T, valid bool) *T {
	if !valid {
		return nil
	}
	return &value
}

func translate(err error) error {
	if errors.Is(err, pgx.ErrNoRows) {
		return &domain.Problem{Kind: domain.Missing, Message: "Record not found"}
	}
	pgErr, ok := errors.AsType[*pgconn.PgError](err)
	if !ok {
		return err
	}
	switch pgErr.Code {
	case "HB404":
		return &domain.Problem{Kind: domain.Missing, Message: pgErr.Message}
	case "HB409":
		return &domain.Problem{Kind: domain.Conflict, Message: pgErr.Message}
	case "HB400":
		return &domain.Problem{Kind: domain.Invalid, Message: pgErr.Message}
	case "23503", "23505":
		return &domain.Problem{Kind: domain.Conflict, Message: "Record conflicts with existing data"}
	case "23502", "23514", "22003", "22007", "22008", "22P02":
		return &domain.Problem{Kind: domain.Invalid, Message: "Invalid data"}
	case "40001", "40P01":
		return &domain.Problem{Kind: domain.Conflict, Message: "Concurrent update, retry the request"}
	default:
		return err
	}
}

func collect[T any](rows pgx.Rows, err error) ([]T, error) {
	if err != nil {
		return nil, translate(err)
	}
	result, err := pgx.CollectRows(rows, pgx.RowToStructByPos[T])
	return result, translate(err)
}

func scanRows[T any](rows pgx.Rows, err error, scan func(pgx.Row) (T, error)) ([]T, error) {
	if err != nil {
		return nil, translate(err)
	}
	result, err := pgx.CollectRows(rows, func(row pgx.CollectableRow) (T, error) { return scan(row) })
	return result, translate(err)
}

func (s *Store) list(ctx context.Context, query string, options domain.ListOptions, args pgx.StrictNamedArgs) (pgx.Rows, error) {
	// имя колонки нельзя передать параметром
	order := pgx.Identifier{"t", options.Sort}.Sanitize()
	if options.Descending {
		order += " DESC"
	}
	if options.Sort != "id" {
		order += ", t.id"
	}
	args["limit"], args["offset"] = options.Limit, options.Offset
	return s.pool.Query(ctx, fmt.Sprintf(query, order), args)
}

func deleted(tag pgconn.CommandTag, err error) error {
	if err == nil && tag.RowsAffected() == 0 {
		return translate(pgx.ErrNoRows)
	}
	return translate(err)
}
