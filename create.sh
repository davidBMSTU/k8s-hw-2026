#!/bin/bash
set -e

IMAGE=127.0.0.1:5000/image-storage:latest

docker build -t "$IMAGE" ./server_image
docker push "$IMAGE"
kubectl apply -f k8s/minio-service.yaml
kubectl apply -f k8s/minio-statefulset.yaml
kubectl apply -f k8s/server-service.yaml
kubectl apply -f k8s/server-deployment.yaml
kubectl get pods
