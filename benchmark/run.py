"""Замеры на отдельном томе PostgreSQL. Нужны Python 3 и Docker Compose."""

import argparse
import csv
import os
from pathlib import Path
import re
import secrets
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / ".cache" / "benchmark"
QUERIES = ROOT / "internal" / "store" / "queries"
RUNS = 5


def compose(*args, sql=None):
    result = subprocess.run(
        ["docker", "compose", "-p", PROJECT, "--env-file", ".env.example", "-f", "compose.yaml", *args],
        cwd=ROOT, env=ENV, check=True, input=sql, encoding="utf-8",
        stdout=subprocess.PIPE if sql is not None else None,
    )
    return result.stdout


def psql(sql, *params):
    return compose("exec", "-T", "postgres", "psql", "-XqAt", "-v", "ON_ERROR_STOP=1",
                   "-U", "hotel", "-d", ENV["POSTGRES_DB"], *params, sql=sql).strip()


def samples(query, sql):
    # для записи копируем только структуру и индексы, без внешних ключей и триггеров
    if query == "insert":
        setup = """BEGIN;
            CREATE TABLE bench_insert (LIKE booking_rooms INCLUDING ALL);
            CREATE TEMP TABLE batch ON COMMIT DROP AS
                SELECT * FROM booking_rooms ORDER BY id LIMIT 5000;"""
        reset = "TRUNCATE bench_insert;"
    else:
        setup, reset = "BEGIN; SET LOCAL ROLE hotel_api;", ""
    run = "\n" + reset + "\n" + r"\echo ===PLAN===" + "\nEXPLAIN (ANALYZE, BUFFERS, WAL) " + sql + ";\n"
    plans = psql(setup + run * (RUNS + 1) + "ROLLBACK;").split("===PLAN===")[2:]
    if len(plans) != RUNS:
        raise RuntimeError(query)
    for plan in plans:
        elapsed = float(re.search(r"Execution Time: ([0-9.]+) ms", plan).group(1))
        buffers = re.search(r"Buffers: shared ([^,\n]+)", plan).group(1)
        blocks = dict(re.findall(r"(hit|read)=(\d+)", buffers))
        wal = re.search(r"WAL: .*?bytes=(\d+)", plan)
        yield (elapsed, int(blocks.get("hit", 0)), int(blocks.get("read", 0)),
               int(wal[1]) if wal else 0), plan.strip()


def measure(phase, queries, results, writer):
    plans = []
    for name, sql in queries.items():
        if name != "insert":
            data = psql("SET ROLE hotel_api;\n" + sql + ";")
            if not data or data != results.setdefault(name, data):
                raise RuntimeError(f"{name}: пустая выборка или изменился результат")
        runs = list(samples(name, sql))
        for number, (metrics, _) in enumerate(runs, 1):
            writer.writerow([phase, name, number, *metrics])
        (ms, hit, read, wal), plan = sorted(runs, key=lambda item: item[0][0])[RUNS // 2]
        print(f"{phase:6} {name:14} {ms:9.3f} ms    hit={hit} read={read} wal={wal}", flush=True)
        plans.append(f"--- {name} ---\n{plan}\n")
    (OUTPUT / f"{phase}.txt").write_text("\n".join(plans), encoding="utf-8")


def benchmark(rows):
    compose("up", "-d", "--wait", "postgres")
    psql((ROOT / "benchmark/generate.sql").read_text(encoding="utf-8"), "-v", f"rows={rows}")
    compose("run", "-T", "--build", "--rm", "--no-deps", "migrate")
    # обе серии используют текущие таблицы, представления и запросы
    indexes = ("booking_rooms_booking_id_idx", "booking_rooms_date_from_idx", "booking_rooms_departure_idx")
    definitions = psql("SELECT pg_get_indexdef(indexrelid) || ';' FROM pg_index "
                       f"WHERE indexrelid::regclass::text IN {indexes} ORDER BY indexrelid;")
    if len(definitions.splitlines()) != len(indexes):
        raise RuntimeError("не найдены индексы для сравнения")
    psql("DROP INDEX " + ", ".join(indexes) + ";")
    psql("VACUUM (ANALYZE);")
    count = int(psql("SELECT count(*) FROM booking_rooms;"))
    if count != rows + 2000:
        raise RuntimeError(f"неожиданное число проживаний: {count}")

    hotel = psql("SELECT id FROM hotels WHERE name = 'Отель «Балтика»';")
    params = {"hotel_id": f"'{hotel}'::uuid", "booking_id": "md5('booking-1')::uuid",
              "date_from": "DATE '2026-08-27'", "date_to": "DATE '2026-08-29'",
              "limit": "50", "offset": "0"}
    queries = {}
    for name in ("booking", "available", "arrivals", "service-sales"):
        source = (QUERIES / f"{name}.sql").read_text(encoding="utf-8").rstrip().rstrip(";")
        queries[name] = re.sub(r"@(\w+)", lambda m: params[m[1]], source)
    queries["insert"] = "INSERT INTO bench_insert SELECT * FROM batch"

    OUTPUT.mkdir(parents=True, exist_ok=True)
    environment = psql("""SELECT version();
        SELECT 'shared_buffers=' || current_setting('shared_buffers'),
               'work_mem=' || current_setting('work_mem');
        SELECT 'bookings', count(*) FROM bookings UNION ALL
        SELECT 'booking_rooms', count(*) FROM booking_rooms UNION ALL
        SELECT 'booking_services', count(*) FROM booking_services UNION ALL
        SELECT 'payments', count(*) FROM payments;""")
    results = {}
    with (OUTPUT / "runs.csv").open("w", newline="", encoding="utf-8") as out:
        writer = csv.writer(out, lineterminator="\n")
        writer.writerow(["phase", "query", "run", "ms", "shared_hit", "shared_read", "wal_bytes"])
        measure("before", queries, results, writer)
        # между замерами меняем только индексы
        psql(definitions)
        measure("after", queries, results, writer)

    sizes = psql("""SELECT indexrelid::regclass, pg_relation_size(indexrelid)
        FROM pg_index WHERE indrelid = 'booking_rooms'::regclass ORDER BY 1;""")
    (OUTPUT / "environment.txt").write_text(environment + "\n\n" + sizes + "\n", encoding="utf-8")
    print(environment, sizes, f"Планы и замеры: {OUTPUT}", sep="\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rows", type=int, default=100000, help="добавочные брони")
    count = parser.parse_args().rows
    if count < 100000:
        parser.error("для замера нужно минимум 100000 броней")
    suffix = secrets.token_hex(8)
    PROJECT = "hotel-bench-" + suffix
    ENV = dict(os.environ, POSTGRES_DB="hotel_bench_" + suffix, POSTGRES_USER="hotel",
               POSTGRES_PORT="0", POSTGRES_PASSWORD=secrets.token_hex(24),
               HOTEL_API_PASSWORD=secrets.token_hex(24))
    try:
        benchmark(count)
    finally:
        compose("down", "--volumes", "--timeout", "5")
