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

test_sql() {
    test_compose exec -T postgres psql -XqAt -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" "$@"
}

snapshot() {
    test_sql -c "SELECT count(*), md5(string_agg(ROW(id, user_id, created_at,
                     CASE WHEN status = 'checked_in' THEN 'confirmed' ELSE status END)::text, '' ORDER BY id))
                 FROM bookings;
                 SELECT count(*), md5(string_agg(ROW(br.id, br.booking_id, br.room_id,
                     br.date_from, br.date_to, $1)::text, '' ORDER BY br.id))
                 FROM booking_rooms br JOIN bookings b ON b.id = br.booking_id;
                 SELECT count(*), md5(string_agg(p::text, '' ORDER BY id)) FROM payments p;"
}

trap 'test_compose down --volumes --timeout 5' EXIT
test_compose up -d --wait postgres
before=$(snapshot "CASE b.status WHEN 'checked_in' THEN 'checked_in'
    WHEN 'completed' THEN 'checked_out' ELSE 'not_checked_in' END")
test_compose run --build --rm --no-deps migrate
[ "$before" = "$(snapshot br.status)" ] || { echo "ошибка переноса броней, проживаний или платежей" >&2; exit 1; }
test_sql -f - < scripts/checks.sql
test_sql -f - < queries.sql > /dev/null

for expected in '9|2|7' '9|0|9'; do
    report=$(test_sql -f /import_users.sql < seed/guests.csv)
    [ "$(printf '%s\n' "$report" | tail -n 1)" = "$expected" ] || { echo "$report" >&2; exit 1; }
done
echo "миграции, аудит, ограничения и повторный импорт проверены"

address=$(test_compose port postgres 5432)

export HOTEL_TEST_DATABASE_URL="postgres://hotel_api:$HOTEL_API_PASSWORD@$address/$POSTGRES_DB?sslmode=disable"
export HOTEL_TEST_ADMIN_URL="postgres://$POSTGRES_USER:$POSTGRES_PASSWORD@$address/$POSTGRES_DB?sslmode=disable"
go test -race -count=1 -v ./...
