FROM golang:1.27 AS build
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY cmd ./cmd
COPY internal ./internal
RUN CGO_ENABLED=0 go build -trimpath -o /out/hotel ./cmd

FROM golang:1.27 AS goose
RUN CGO_ENABLED=0 GOBIN=/out go install -tags='no_clickhouse no_libsql no_mssql no_mysql no_sqlite3 no_vertica no_ydb' github.com/pressly/goose/v3/cmd/goose@v3.30.2

FROM postgres:17 AS migrate
COPY --from=goose /out/goose /usr/local/bin/goose
COPY migrations/goose /migrations
COPY migrations/003_add_dates_and_checks.sql scripts/upgrade.sql scripts/grants.sql /
CMD ["sh", "-ec", "psql -X -v ON_ERROR_STOP=1 -f /upgrade.sql && goose -dir /migrations postgres 'sslmode=disable' up && psql -X -v ON_ERROR_STOP=1 -f /grants.sql"]

FROM golang:1.27 AS swagger
RUN curl -fsSL --retry 3 https://registry.npmjs.org/swagger-ui-dist/-/swagger-ui-dist-5.36.0.tgz -o /tmp/swagger.tgz \
    && echo "685a2b38b5d6eab2dbc096a8596db11cc7409cdb671d2e3bec8f9b017d0d566b  /tmp/swagger.tgz" | sha256sum -c - \
    && mkdir /swagger \
    && tar -xzf /tmp/swagger.tgz -C /swagger --strip-components=1 package/swagger-ui.css package/swagger-ui-bundle.js \
        package/swagger-ui-bundle.js.LICENSE.txt package/LICENSE package/NOTICE

FROM alpine:3 AS api
WORKDIR /app
COPY --from=build /out/hotel /usr/local/bin/hotel
COPY --from=swagger /swagger/ ./swagger-ui/
COPY openapi.yaml .
USER 65532:65532
CMD ["hotel"]
