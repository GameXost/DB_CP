#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

project="hotel-test-$(openssl rand -hex 8)"
POSTGRES_PASSWORD=$(openssl rand -hex 24)
HOTEL_API_PASSWORD=$(openssl rand -hex 24)
export POSTGRES_PASSWORD HOTEL_API_PASSWORD
export POSTGRES_USER=hotel POSTGRES_DB=hotel_booking POSTGRES_PORT=0

test_compose() {
    docker compose -p "$project" --env-file /dev/null -f compose.yaml "$@"
}

trap 'test_compose down --volumes --timeout 5' EXIT
test_compose up -d --wait postgres
test_compose run --build --rm --no-deps migrate
address=$(test_compose port postgres 5432)

export HOTEL_TEST_DATABASE_URL="postgres://hotel_api:$HOTEL_API_PASSWORD@$address/$POSTGRES_DB?sslmode=disable"
export HOTEL_TEST_ADMIN_URL="postgres://$POSTGRES_USER:$POSTGRES_PASSWORD@$address/$POSTGRES_DB?sslmode=disable"
go test -race -count=1 -v ./...
