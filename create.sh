#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export KUBECONFIG="${KUBECONFIG:-/etc/rancher/k3s/k3s.yaml}"

# 0. NodePort 7272 выходит за диапазон по умолчанию (30000-32767) — расширяем его в K3s
CFG=/etc/rancher/k3s/config.yaml
if ! sudo grep -qs "service-node-port-range" "$CFG"; then
  echo ">> настраиваю service-node-port-range и перезапускаю k3s"
  sudo mkdir -p /etc/rancher/k3s
  printf 'kube-apiserver-arg:\n  - "service-node-port-range=1024-32767"\n' | sudo tee -a "$CFG" >/dev/null
  sudo systemctl restart k3s
  until kubectl get nodes >/dev/null 2>&1; do sleep 2; done
fi

# 1. локальный registry
docker start registry >/dev/null 2>&1 || docker run -d --restart=always -p 5000:5000 --name registry registry:2

# 2. сборка и публикация образа
docker build -t localhost:5000/file-server:latest server_image/
docker push localhost:5000/file-server:latest

# 3. ресурсы Kubernetes
kubectl apply -f k8s/00-minio-secret.yaml
kubectl apply -f k8s/10-minio.yaml
kubectl apply -f k8s/20-server.yaml
kubectl rollout restart deployment/file-server >/dev/null

kubectl rollout status statefulset/minio --timeout=180s
kubectl rollout status deployment/file-server --timeout=180s
kubectl get pods
