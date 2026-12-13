# База бронирования отелей

Для запуска нужен Docker с Compose. Скопируйте `.env.example` в `.env` и задайте разные пароли `POSTGRES_PASSWORD` и `HOTEL_API_PASSWORD`.

```sh
cp .env.example .env
```

После настройки паролей запустите базу и проверьте список таблиц.

```sh
docker compose up -d --wait postgres
docker compose run --build --rm --no-deps migrate
docker compose exec postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"'
```

На пустом томе PostgreSQL выполняет `schema.sql`, миграции `001`–`003` и `seed/seed.sql`. Сервис `migrate` применяет миграции Goose и выдаёт права роли `hotel_api`.
Для подключения `127.0.0.1`, порт, реквизиты из `.env`. Если порт занят -> заменить `POSTGRES_PORT`.

[Описание базы и ER-диаграмма](DATABASE.md)
