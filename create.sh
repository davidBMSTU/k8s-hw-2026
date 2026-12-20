#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

docker build -t localhost:5000/file-server:v1 ./server_image
docker push localhost:5000/file-server:v1

sudo kubectl apply -f k8s/minio-service.yaml
sudo kubectl apply -f k8s/minio-statefulset.yaml

sudo kubectl rollout status statefulset/minio --timeout=180s

sudo kubectl apply -f k8s/server-deployment.yaml
sudo kubectl apply -f k8s/server-service.yaml

sudo kubectl rollout restart deployment/backend
sudo kubectl rollout status deployment/backend --timeout=180s