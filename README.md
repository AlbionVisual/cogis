# Cogis dump loader (Postgres 17)

Этот набор файлов позволяет поднять **отдельный** PostgreSQL 17 контейнер (с PostGIS образа) и при первом запуске импортировать дамп в plain SQL формате (gzip).

## Быстрый старт

Положи файл дампа в `./dump/` (по умолчанию ожидается `./dump/cogis-stim-06-05`).

Запуск:

```bash
docker compose down -v
docker compose up -d
docker logs -f cogis-postgres17-db
```

Файл дампа намеренно не хранится в git (см. `.gitignore`). Каждый пользователь кладёт его сам в `dump/`.

## Настройки импорта данных

Переменная `COGIS_SAMPLE_ROWS`:

- `-1`: залить **всё**
- `0`: залить **только схему**, без данных
- `100`: первые 100 строк **каждой** таблицы (и так далее)

Примеры:

```bash
COGIS_SAMPLE_ROWS=0 docker compose up -d
COGIS_SAMPLE_ROWS=100 docker compose up -d
COGIS_SAMPLE_ROWS=-1 docker compose up -d
```

## Сбросить БД и прогнать init заново

```bash
docker compose down -v
docker compose up -d
```

## Подключение из pgAdmin (Windows)

Подключайся к `localhost:${COGIS_PG_PORT}` (по умолчанию `5433`).

