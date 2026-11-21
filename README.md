# База бронирования отелей

Для запуска нужен Docker с Compose. Скопируйте `.env.example` в `.env` и укажите свой `POSTGRES_PASSWORD`.

```sh
cp .env.example .env
```

После настройки пароля запустите базу и проверьте список таблиц.

```sh
docker compose up -d
docker compose exec postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"'
```

На пустом томе автоматически применяются `schema.sql`, `001` и `002`.
Для подключения `127.0.0.1`, порт, реквизиты из `.env`. Если порт занят -> заменить `POSTGRES_PORT`.

[Описание базы и ER-диаграмма](DATABASE.md)
