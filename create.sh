#!/usr/bin/env bash
set -euo pipefail

IMAGE="localhost:5000/reports-server:latest"

docker build -t "$IMAGE" ./server_image
docker push "$IMAGE"

kubectl apply -f k8s/minio-secret.yaml
kubectl apply -f k8s/minio-service.yaml
kubectl apply -f k8s/minio-statefulset.yaml
kubectl apply -f k8s/server-deployment.yaml
kubectl apply -f k8s/server-service.yaml

kubectl rollout status statefulset/minio --timeout=120s
kubectl rollout status deployment/reports-server --timeout=120s
