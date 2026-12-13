package store

import (
	"context"
	_ "embed"

	"hotelbooking/internal/domain"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgtype"
)

//go:embed queries/users.sql
var usersSQL string

//go:embed queries/user.sql
var userSQL string

//go:embed queries/create-user.sql
var createUserSQL string

//go:embed queries/update-user.sql
var updateUserSQL string

//go:embed queries/delete-user.sql
var deleteUserSQL string

func (s *Store) ListUsers(ctx context.Context, filter domain.UserFilter) ([]domain.User, error) {
	rows, err := s.list(ctx, usersSQL, filter.ListOptions, pgx.StrictNamedArgs{
		"search": nullableString(filter.Search),
	})
	return scanRows(rows, err, scanUser)
}

func (s *Store) GetUser(ctx context.Context, id string) (domain.User, error) {
	return scanUser(s.pool.QueryRow(ctx, userSQL, pgx.StrictNamedArgs{"id": id}))
}

func (s *Store) CreateUser(ctx context.Context, input domain.CreateUser) (domain.User, error) {
	return scanUser(s.pool.QueryRow(ctx, createUserSQL, pgx.StrictNamedArgs{
		"name":  input.Name,
		"email": input.Email,
		"phone": input.Phone,
	}))
}

func (s *Store) UpdateUser(ctx context.Context, id string, changes domain.UserChanges) (domain.User, error) {
	return scanUser(s.pool.QueryRow(ctx, updateUserSQL, pgx.StrictNamedArgs{
		"id":        id,
		"name":      changes.Name,
		"email_set": changes.Email.Set,
		"email":     changes.Email.Value,
		"phone_set": changes.Phone.Set,
		"phone":     changes.Phone.Value,
	}))
}

func (s *Store) DeleteUser(ctx context.Context, id string) error {
	return deleted(s.pool.Exec(ctx, deleteUserSQL, pgx.StrictNamedArgs{"id": id}))
}

func scanUser(row pgx.Row) (domain.User, error) {
	var id pgtype.UUID
	var name string
	var email, phone pgtype.Text
	err := row.Scan(&id, &name, &email, &phone)
	return domain.User{
		ID: id.String(), Name: name,
		Email: optional(email.String, email.Valid),
		Phone: optional(phone.String, phone.Valid),
	}, translate(err)
}
