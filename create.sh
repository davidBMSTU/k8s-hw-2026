#!/bin/bash
set -e

docker build -t localhost:5000/study-notes-server:v1 ./server_image
docker push localhost:5000/study-notes-server:v1

kubectl apply -f k8s/minio.yaml
kubectl apply -f k8s/server.yaml
