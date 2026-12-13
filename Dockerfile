FROM golang:1.27 AS goose
RUN CGO_ENABLED=0 GOBIN=/out go install -tags='no_clickhouse no_libsql no_mssql no_mysql no_sqlite3 no_vertica no_ydb' github.com/pressly/goose/v3/cmd/goose@v3.30.2

FROM postgres:17 AS migrate
COPY --from=goose /out/goose /usr/local/bin/goose
COPY migrations/goose /migrations
COPY migrations/003_add_dates_and_checks.sql scripts/upgrade.sql scripts/grants.sql /
CMD ["sh", "-ec", "psql -X -v ON_ERROR_STOP=1 -f /upgrade.sql && goose -dir /migrations postgres 'sslmode=disable' up && psql -X -v ON_ERROR_STOP=1 -f /grants.sql"]
