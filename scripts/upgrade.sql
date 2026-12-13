-- на старом томе скрипты инициализации не запускаются
SELECT NOT EXISTS (
    SELECT FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'bookings' AND column_name = 'created_at'
) AS needs_dates \gset
\if :needs_dates
    \ir 003_add_dates_and_checks.sql
\endif
