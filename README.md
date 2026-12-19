# Файловое хранилище на Kubernetes

Приложение для файлового хранения, разработанное в рамках курса «Современные облачные системы». Проект реализует загрузку и скачивание файлов с исходным кодом программ через HTTP-сервер на FastAPI с использованием MinIO и K3s, обеспечивая сохранность данных при перезапуске Pod MinIO.

## Компоненты приложения

| Компонент | Образ | Ресурсы Kubernetes |
|---|---|---|
| HTTP-сервер | Собственный образ, свой кастомный сервер на удобном вам языке | `Deployment` для запуска сервера и `Service` типа `NodePort` для доступа по адресу `http://localhost:7272` |
| MinIO | Стандартный публичный образ MinIO. | `StatefulSet` с постоянным томом (PV), который выделяет Local Path Provisioner |

Сервер поддерживает две операции:

- **POST** — принимает файл от клиента и записывает его в MinIO (write запрос)
- **GET** — читает запрошенный файл из MinIO и возвращает его клиенту (read запрос)

Приложение предназначено для хранения исходных кодов программ. Пользователь загружает файлы в хранилище documents и может скачать их по имени.

## Структура репозитория

```text
.
├── server_image/
│   ├── main.py
│   ├── Dockerfile
│   └── requirements.txt
├── k8s/
│   └── pod.yaml
├── screenshots/
│   ├── minio.jpg
│   └── terminal.jpg
├── create.sh
├── write.sh
├── read.sh
├── stop_minio.sh
└── README.md
```

## Скрипты

| Команда | Что она делает |
|---|---|
| `./create.sh` | Собирает образ HTTP-сервера, отправляет его в локальный registry, доступный K3s, и создаёт все необходимые ресурсы Kubernetes, включая Deployment сервера и StatefulSet MinIO |
| `./write.sh <filename>` | Принимает путь к файлу и отправляет его на HTTP-сервер POST-запросом |
| `./read.sh <filename>` | Принимает имя файла и скачивает его с HTTP-сервера GET-запросом |
| `./stop_minio.sh` | Удаляет Pod MinIO. StatefulSet должен создать его заново с тем же постоянным томом |

## Запуск приложения

Для запуска необходимы установленные Docker и K3s, локальный registry на порту 5000 и настроенный диапазон портов NodePort, включающий порт 7272.

### 1. Развертывание приложения

```bash
./create.sh
kubectl get pods
```

### 2. Загрузка файла

```bash
./write.sh <filename>
```

### 3. Скачивание файла

```bash
./read.sh <filename>
```

Скачанный файл сохраняется под именем `downloaded_<filename>`.

### 4. Перезапуск MinIO

```bash
./stop_minio.sh
kubectl rollout status statefulset/minio --timeout=120s
kubectl get pods
```

### 5. Проверка сохранности данных

```bash
rm -f downloaded_<filename>
./read.sh <filename>
cmp <filename> downloaded_<filename> && echo "done."
```

Совпадение содержимого файлов подтверждает сохранность данных после перезапуска MinIO.

### 6. Доступ к веб-интерфейсу MinIO

```bash
kubectl port-forward svc/minio 9001:9001
```

Веб-интерфейс доступен по адресу `http://localhost:9001`.
