#!/usr/bin/env bash
set -euo pipefail

IMAGE="localhost:5000/http-server:latest"

if ! curl -sf http://localhost:5000/v2/ >/dev/null 2>&1; then
  if docker ps -a --format '{{.Names}}' | grep -qx 'registry'; then
    docker start registry
  else
    docker run -d -p 5000:5000 --restart=always --name registry registry:2
  fi
fi

docker build -t "$IMAGE" ./server_image
docker push "$IMAGE"

kubectl apply -f k8s/minio.yaml
kubectl apply -f k8s/server.yaml

kubectl rollout status statefulset/minio --timeout=120s
kubectl rollout status deployment/http-server --timeout=120s