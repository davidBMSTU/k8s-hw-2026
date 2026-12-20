#!/usr/bin/env bash
set -e
cd "$(dirname "$0")"

IMAGE=localhost:5000/photo-server:latest

# Гарантируем, что контейнер registry существует и запущен
docker inspect registry >/dev/null 2>&1 || docker run -d --restart=always -p 5000:5000 --name registry registry:2
docker start registry >/dev/null 2>&1 || true

# Сборка и пуш образа
docker build -t "$IMAGE" server_image/
docker push "$IMAGE"

# Ресурсы Kubernetes
kubectl apply -f k8s/

# Ждём готовности
kubectl rollout status statefulset/minio --timeout=180s
kubectl rollout status deployment/photo-server --timeout=180s