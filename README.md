# Cloud File Storage - решение практического задания по Kubernetes

Проект разворачивает HTTP-сервис загрузки/скачивания файлов и MinIO в K3s.
Файлы сохраняются в S3-bucket `uploads`. Данные MinIO хранятся на PVC, который
создаёт стандартный для K3s `local-path` provisioner.

## Состав проекта

```text
.
├── server_image/
│   ├── app.py
│   ├── requirements.txt
│   └── Dockerfile
├── k8s/
│   ├── 00-namespace.yaml
│   ├── 01-minio-secret.yaml
│   ├── 02-minio-headless-service.yaml
│   ├── 03-minio-service.yaml
│   ├── 04-minio-statefulset.yaml
│   ├── 05-file-server-deployment.yaml
│   └── 06-file-server-service.yaml
├── screenshots/
├── create.sh
├── write.sh
├── read.sh
└── stop_minio.sh
```

## Архитектура и адреса

- HTTP API: `http://localhost:7272`.
- MinIO Console: `http://localhost:9001`.
- MinIO S3 API внутри кластера: `http://minio:9000`.
- HTTP-сервис: `Deployment` + `Service` типа `NodePort` (`30080`).
- MinIO: `StatefulSet` с `volumeClaimTemplates`, `storageClassName: local-path`.
- PVC MinIO называется `data-minio-0`; StatefulSet повторно подключает его к новому Pod `minio-0`.

**Почему у NodePort не порт 7272.** В стандартной конфигурации Kubernetes NodePort выбирается из диапазона
`30000–32767`. Поэтому Service использует `nodePort: 30080`, а `create.sh` поднимает локальный
`kubectl port-forward` с `localhost:7272` на Service. Это сохраняет требуемый адрес клиента и
не требует менять параметры API-сервера Kubernetes. При желании можно обращаться к NodePort
напрямую как `http://<IP-узла-K3s>:30080`.

## Перед началом: доступ kubectl к K3s

Cкопируйте kubeconfig K3s в стандартное расположение. Это
особенно важно, если `kubectl` пытается читать `/etc/rancher/k3s/k3s.yaml` напрямую и
получает `Permission denied`:

```bash
mkdir -p ~/.kube
sudo install -o "$(id -u)" -g "$(id -g)" -m 600 \
  /etc/rancher/k3s/k3s.yaml "$HOME/.kube/config"
unset KUBECONFIG
kubectl get nodes
kubectl get pods -A
```

До развёртывания приложения узел должен быть `Ready`, а системные Pod'ы K3s — в состоянии
`Running`/`Ready`. Если они `Pending`, сначала проверьте события через `kubectl describe pod`
и `kubectl describe node`; скрипт приложения эту проблему не исправляет.

## 0. Подготовка локального registry

Скрипт `create.sh` ожидает registry, доступный Docker и K3s по адресу `localhost:5000`.
Если у вас уже есть такой registry — используйте его. Иначе на машине с Docker запустите:

```bash
docker run -d --restart=unless-stopped --name k3s-local-registry -p 5000:5000 registry:2
```

Убедитесь, что Docker может отправлять образы в этот HTTP-registry:

```bash
curl http://localhost:5000/v2/
```

Для K3s настройте `/etc/rancher/k3s/registries.yaml` (если он уже настроен, не перезаписывайте
существующие настройки, а добавьте этот registry в текущую конфигурацию):

```yaml
mirrors:
  "localhost:5000":
    endpoint:
      - "http://localhost:5000"
```

После изменения конфигурации перезапустите K3s:

```bash
sudo systemctl restart k3s
```

Если K3s работает на отдельной VM/узле, `localhost` внутри K3s будет указывать на сам этот узел,
а не на ваш компьютер. В таком случае используйте IP/hostname, доступный и Docker, и узлу K3s:

```bash
REGISTRY=192.168.1.10:5000 ./create.sh
```

И укажите тот же адрес в `registries.yaml` и в команде `docker push`.

## 1. Ручное создание ресурсов (для демонстрации в скриншоте)

Сначала соберите и отправьте образ сервера в registry:

```bash
docker build -t localhost:5000/cloud-file-server:1.0 ./server_image
docker push localhost:5000/cloud-file-server:1.0
```

Затем выполните команды `kubectl` по одной — эти же манифесты применяет `create.sh`:

```bash
kubectl apply -f k8s/00-namespace.yaml
kubectl apply -f k8s/01-minio-secret.yaml
kubectl apply -f k8s/02-minio-headless-service.yaml
kubectl apply -f k8s/03-minio-service.yaml
kubectl apply -f k8s/04-minio-statefulset.yaml
kubectl rollout status statefulset/minio -n file-storage --timeout=180s
kubectl apply -f k8s/05-file-server-deployment.yaml
kubectl apply -f k8s/06-file-server-service.yaml
kubectl get pods -n file-storage -o wide
```

Проверьте, что оба Pod находятся в состоянии `Running` и готовы (`READY 1/1`). Манифест
Deployment содержит образ `localhost:5000/cloud-file-server:1.0` по умолчанию. Если registry
имеет другой адрес, измените образ в команде `kubectl set image`:

```bash
kubectl set image deployment/file-server file-server=192.168.1.10:5000/cloud-file-server:1.0 -n file-storage
kubectl rollout status deployment/file-server -n file-storage --timeout=180s
```

## 2. Запуск HTTP-доступа и загрузка файла

Для ручного запуска локального прокси (если `create.sh` ещё не запускался):

```bash
kubectl port-forward -n file-storage svc/file-server 7272:80
```

Оставьте эту команду работать. В другом терминале:

```bash
echo 'Hello from K3s and MinIO' > example.txt
./write.sh ./example.txt
```

`write.sh` отправляет файл методом `POST` в `POST /api/files` как multipart-поле `file`.
Сервер сохраняет файл в bucket `uploads`.

## 3. Просмотр MinIO Web UI

В отдельном терминале выполните:

```bash
kubectl port-forward -n file-storage svc/minio 9001:9001
```

Откройте <http://localhost:9001>. Учётные данные для демонстрационного стенда заданы в
`k8s/01-minio-secret.yaml`:

- Login: `minioadmin`
- Password: `minioadmin123`

В консоли MinIO откройте bucket `uploads`. В нём должен находиться `example.txt`.
Для публичного/боевого окружения обязательно замените демонстрационные credentials и не
храните секреты в открытом Git-репозитории.

## 4. Показать каталог постоянного тома на узле

Посмотрите PVC и PV:

```bash
kubectl get pvc -n file-storage
kubectl get pv
```

Получите имя PV и путь, который Local Path Provisioner выделил под MinIO:

```bash
PV=$(kubectl get pvc data-minio-0 -n file-storage -o jsonpath='{.spec.volumeName}')
DATA_DIR=$(kubectl get pv "$PV" -o jsonpath='{.spec.hostPath.path}')
echo "PV=$PV"
echo "MinIO data directory=$DATA_DIR"
sudo ls -lah "$DATA_DIR"
```

Для стандартного K3s Local Path Provisioner путь обычно находится под
`/var/lib/rancher/k3s/storage/`. Используйте фактический путь из `kubectl get pv`, а не
подставляйте его вручную.

## 5. Удаление Pod MinIO и проверка сохранности

```bash
./stop_minio.sh
kubectl get pods -n file-storage -o wide
```

`stop_minio.sh` удаляет только Pod `minio-0`, дожидается создания нового Pod с другим UID и
проверяет его готовность. PVC/PV при этом не удаляются.

Скачайте файл и сравните его с оригиналом:

```bash
./read.sh example.txt
cmp ./example.txt ./downloads/example.txt && echo 'OK: файл сохранился после рестарта MinIO'
```

Если `cmp` ничего не вывел и вернул код `0`, файлы побайтно совпадают.

## HTTP API

| Метод | URL | Назначение |
|---|---|---|
| `GET` | `/health/live` | Проверка, что HTTP-процесс работает |
| `GET` | `/health/ready` | Проверка доступности MinIO и bucket |
| `POST` | `/api/files` | Загрузка файла; multipart-поле называется `file` |
| `GET` | `/api/files/<filename>` | Скачивание файла по имени |

Пример без скриптов:

```bash
curl -F 'file=@example.txt' http://localhost:7272/api/files
curl -fL http://localhost:7272/api/files/example.txt -o downloaded-example.txt
cmp example.txt downloaded-example.txt
```

Ограничение размера загрузки по умолчанию — 100 MiB (`MAX_UPLOAD_MB` в Deployment).

## 6. Скрипт полного развёртывания

После того как registry настроен и доступен K3s, достаточно выполнить:

```bash
chmod +x create.sh write.sh read.sh stop_minio.sh
./create.sh
```

Скрипт собирает и отправляет образ, применяет Kubernetes-манифесты по очереди, дожидается
готовности MinIO и HTTP Deployment, затем запускает port-forward на `localhost:7272` в фоне.
Лог port-forward находится в `.run/file-server-port-forward.log`.

Параметры можно переопределять через переменные окружения:

```bash
REGISTRY=localhost:5000 IMAGE_TAG=1.1 ./create.sh
BASE_URL=http://localhost:7272 ./write.sh ./example.txt
DOWNLOAD_DIR=./downloads ./read.sh example.txt
```
