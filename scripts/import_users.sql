\set ON_ERROR_STOP on
BEGIN;
SET LOCAL ROLE hotel_api;

CREATE TEMP TABLE incoming (
    n bigint GENERATED ALWAYS AS IDENTITY,
    name text,
    email text,
    phone text
) ON COMMIT DROP;

-- pstdin читает сам csv, даже когда команды взяты из файла
\copy incoming (name, email, phone) FROM pstdin WITH (FORMAT csv, HEADER MATCH, ENCODING 'UTF8')

CREATE TEMP TABLE result ON COMMIT DROP AS
WITH cleaned AS (
    SELECT n, NULLIF(btrim(name), '') AS name, NULLIF(btrim(email), '') AS email,
           NULLIF(btrim(phone), '') AS phone
    FROM incoming
), checked AS (
    SELECT *, CASE
        WHEN name IS NULL OR name ~ '[[:cntrl:]]' THEN 'некорректное имя'
        WHEN email IS NULL AND phone IS NULL THEN 'нет контакта для сверки'
        WHEN email IS NOT NULL AND email !~ '^[^[:space:]@]+@[^[:space:]@.]+(\.[^[:space:]@.]+)+$'
            THEN 'некорректная почта'
        WHEN phone IS NOT NULL AND phone !~ '^[+]?[0-9]{7,15}$' THEN 'некорректный телефон'
    END AS issue
    FROM cleaned
), classified AS (
    -- пропускаем всю спорную группу, чтобы результат не зависел от порядка строк
    SELECT n, name, email, phone, CASE
        WHEN issue IS NOT NULL THEN issue
        WHEN email IS NOT NULL AND count(*) FILTER (WHERE issue IS NULL) OVER (PARTITION BY email) > 1
            THEN 'почта повторяется в файле'
        WHEN phone IS NOT NULL AND count(*) FILTER (WHERE issue IS NULL) OVER (PARTITION BY phone) > 1
            THEN 'телефон повторяется в файле'
    END AS issue
    FROM checked
), added AS (
    INSERT INTO users (name, email, phone)
    SELECT name, email, phone FROM classified
    WHERE issue IS NULL
    ORDER BY email, phone
    ON CONFLICT DO NOTHING
    RETURNING coalesce(email, phone) AS contact
)
SELECT c.n, CASE WHEN c.issue IS NOT NULL THEN c.issue
                WHEN a.contact IS NULL THEN 'контакт уже есть в базе' END AS issue
FROM classified c LEFT JOIN added a ON a.contact = coalesce(c.email, c.phone);

SELECT n AS record, issue FROM result WHERE issue IS NOT NULL ORDER BY n;
SELECT count(*) AS total, count(*) FILTER (WHERE issue IS NULL) AS imported,
       count(issue) AS rejected
FROM result;
COMMIT;
