# Практическое задание с kubernetes

**Курс «Современные облачные системы»**

Разработайте HTTP-сервер для загрузки и скачивания файлов, разверните его вместе с MinIO в кластере K3s и покажите, что несмотря на рестарт контейнера данные из минио не теряются

## Что развернуть

| Компонент | Образ | Ресурсы Kubernetes |
|---|---|---|
| HTTP-сервер | Собственный образ, свой кастомный сервер на удобном вам языке | `Deployment` для запуска сервера и `Service` типа `NodePort` для доступа по адресу `http://localhost:7272` |
| MinIO | Стандартный публичный образ MinIO. | `StatefulSet` с постоянным томом (PV), который выделяет Local Path Provisioner |

Сервер должен поддерживать две операции:

- **POST** — принимает файл от клиента и записывает его в MinIO (write запрос)
- **GET** — читает запрошенный файл из MinIO и возвращает его клиенту (read запрос)

Придумайте свой сценарий: какие файлы хранятся, зачем пользователь их загружает и как указывает, какой файл хочет скачать. Конкретные маршруты и смысл запросов определите самостоятельно.

## Что положить в репозиторий

| Путь | Содержимое |
|---|---|
| `server_image/` | Исходный код HTTP-сервера, `Dockerfile` и остальные файлы, необходимые для сборки образа сервера |
| `k8s/` | Манифесты ресурсов Kubernetes |
| `screenshots/` | Скриншоты с запуском команд и не только |
| Корень репозитория | Четыре Bash-скрипта, описанные ниже. |

## Скрипты

Считайте, что Docker и K3s уже установлены.

| Команда | Что она делает |
|---|---|
| `./create.sh` | Собирает образ HTTP-сервера, отправляет его в локальный registry, доступный K3s, и создаёт все необходимые ресурсы Kubernetes, включая Deployment сервера и StatefulSet MinIO |
| `./write.sh <filename>` | Принимает путь к файлу и отправляет его на HTTP-сервер POST-запросом |
| `./read.sh <filename>` | Принимает имя файла и скачивает его с HTTP-сервера GET-запросом |
| `./stop_minio.sh` | Удаляет Pod MinIO. StatefulSet должен создать его заново с тем же постоянным томом |

## Про скриншоты

Необходимо 2 скриншота.
Первый из web gui minio, который показывает загруженные файлы.

На втором скриншоте необходимо будет показать команды, описанные ниже. Скриншот показывает, что вы действительно что-то запускали. Нужно уместить всё что ниже в один скриншот (постарайтесь, включайте туда только необходимое и самое важное)

1. **Создайте ресурсы.** Сначала выполните команды `kubectl` вручную, по одной. Эти же команды затем включите в `create.sh`. После создания ресурсов покажите вывод `kubectl get pods`.
2. **Загрузите файл.** Отправьте его через `./write.sh <filename>`.
3. **Покажите данные на узле.** Выполните `ls` для каталога, который Local Path Provisioner выделил под том MinIO.
4. **Удалите Pod MinIO.** `kubectl delete pod`, затем с помощью `kubectl get pods` убедитесь, что MinIO снова готов к работе.
5. **Проверьте сохранность файла.** Выполните `./read.sh <filename>` и сравните скачанный файл с исходным, например командой `cmp` или по контрольным суммам.

## конспекты

сделал сервер для хранения конспектов. для запуска нужен linux с docker и k3s, настроенный kubectl и curl от версии 7.87.

для порта 7272 нужно добавить в настройки k3s (`/etc/rancher/k3s/config.yaml`)

```yaml
service-node-port-range: "7000-32767"
```

после этого перезапустить k3s через `sudo systemctl restart k3s` и запустить `./create.sh`.

через `./write.sh ./lecture.txt` можно загрузить конспект в minio. файлы лежат в бакете notes под своими именами. после `./stop_minio.sh` можно скачать файл обратно через `./read.sh lecture.txt`. скачанный файл будет в папке downloads. сервер читает файл целиком в память при скачивании.

для входа в minio я использовал `kubectl port-forward svc/minio 9001:9001`. дальше нужно открыть http://localhost:9001, логин student. пароль можно посмотреть так

```bash
kubectl get secret notes-minio-login -o jsonpath='{.data.MINIO_ROOT_PASSWORD}' | base64 -d
```

образ minio из публичного зеркала `mttjsc/minio`, версия RELEASE.2025-04-22T22-12-26Z закреплена по digest.

проверка была через GitHub Actions и потом вручную на макбуке через colima. скриншоты ручной проверки в папке screenshots. сервер доступен на localhost:7272 через NodePort.

### проверка

сначала собрать образ и запустить registry, создать secret командами из начала create.sh. дальше выполнить по очереди

```bash
kubectl apply -f k8s/minio-service.yaml
kubectl apply -f k8s/minio.yaml
kubectl rollout status statefulset/minio
kubectl apply -f k8s/pod.yaml
kubectl apply -f k8s/notes-service.yaml
kubectl rollout status deployment/notes
kubectl get pods

echo "Конспект лекции" > lecture.txt
./write.sh lecture.txt

pv=$(kubectl get pvc data-minio-0 -o jsonpath='{.spec.volumeName}')
dir=$(kubectl get pv "$pv" -o jsonpath='{.spec.hostPath.path}{.spec.local.path}')
sudo ls "$dir/notes"

kubectl delete pod minio-0
kubectl rollout status statefulset/minio
kubectl wait --for=condition=Ready pod/minio-0 --timeout=3m
kubectl get pods

./read.sh lecture.txt
cmp lecture.txt downloads/lecture.txt
```

если файлы совпали то `cmp` ничего не выведет.
