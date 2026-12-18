#!/bin/bash
set -e

docker build -t localhost:5000/clouds-k8s-server server_image
docker push localhost:5000/clouds-k8s-server

kubectl apply -f k8s/pod.yaml
kubectl rollout restart deployment/file-server
kubectl rollout status statefulset/minio --timeout=180s
kubectl rollout status deployment/file-server --timeout=180s
kubectl get pods
