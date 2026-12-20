#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

if curl --silent --fail http://127.0.0.1:5000/v2/ >/dev/null; then
  echo "Локальный registry уже запущен"
elif ! sudo docker inspect k8s-hw-registry >/dev/null 2>&1; then
  sudo docker run -d --restart unless-stopped --name k8s-hw-registry \
    -p 127.0.0.1:5000:5000 registry:2
else
  registry_image=$(sudo docker inspect -f '{{.Config.Image}}' k8s-hw-registry)
  if [ "$registry_image" != "registry:2" ] && [ "$registry_image" != "k8s-hw-registry:local" ]; then
    echo "Имя k8s-hw-registry уже занято другим контейнером" >&2
    exit 1
  fi
  sudo docker start k8s-hw-registry >/dev/null
fi

registry_config=/etc/rancher/k3s/registries.yaml
if ! sudo test -f "$registry_config"; then
  sudo mkdir -p /etc/rancher/k3s
  printf 'mirrors:\n  "localhost:5000":\n    endpoint:\n      - "http://localhost:5000"\n' | sudo tee "$registry_config" >/dev/null
  sudo systemctl restart k3s
elif ! sudo grep -Fq 'http://localhost:5000' "$registry_config"; then
  echo "Добавьте registry http://localhost:5000 в $registry_config и перезапустите K3s" >&2
  exit 1
fi

sudo docker build -t localhost:5000/file-server:latest ./server_image
sudo docker push localhost:5000/file-server:latest

sudo k3s kubectl apply -f k8s/minio.yaml
sudo k3s kubectl apply -f k8s/server.yaml
sudo k3s kubectl rollout status statefulset/minio --timeout=300s
sudo k3s kubectl rollout restart deployment/file-server
sudo k3s kubectl rollout status deployment/file-server --timeout=300s
sudo k3s kubectl get pods

echo 'Сервер доступен на http://localhost:7272'
