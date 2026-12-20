# Файлы учебных отчётов

Запуск из этой папки (Compose собирает сервер из `Dockerfile`):

```bash
docker compose up -d --build --wait
curl -f --data-binary @README.md -H 'Content-Type: application/octet-stream' http://localhost:7272/files/report.md
curl -f http://localhost:7272/files/report.md -o /tmp/downloaded-report.md
cmp README.md /tmp/downloaded-report.md
```

API: <http://localhost:7272/docs>, схема: `/openapi.json`.
MinIO: <http://localhost:9001>, логин `localadmin`, пароль `localpassword` (локальный стенд).
Используется [Silo](https://github.com/pgsty/silo), совместимый форк MinIO, образ `pgsty/silo:RELEASE.2026-08-06T00-00-00Z`; данные — в томе `minio-data`.

POST сохраняет файл и возвращает `200 {"filename":"report.md"}`; повторная загрузка перезаписывает его.
GET возвращает исходные байты (`application/octet-stream`). Имя без каталогов, в URL кодируется; ошибки: `404` — нет файла, `422` — некорректное имя, `503` — недоступно хранилище. Файлы целиком в памяти: стенд рассчитан на небольшие отчёты.

| Env сервера | Значение |
|---|---|
| `MINIO_ENDPOINT` | Обязательно, `host:port` без схемы |
| `MINIO_ACCESS_KEY` | Обязательно |
| `MINIO_SECRET_KEY` | Обязательно |
| `MINIO_BUCKET` | `files`; создаётся при первой записи |
| `MINIO_SECURE` | `false`; `true` для HTTPS к MinIO |

Без Compose, с доступным MinIO и экспортированными обязательными env:

```bash
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt
.venv/bin/uvicorn main:app --host 0.0.0.0 --port 8000
```

Для этого запуска адрес API — `http://localhost:8000`. В контейнере сервер также слушает `0.0.0.0:8000`.

Проверка пересоздания MinIO: `docker compose up -d --force-recreate --wait minio`, затем повторить GET и `cmp`.
Остановка: `docker compose down` (том сохраняется). Kubernetes и проверка его постоянного тома — отдельный этап.
