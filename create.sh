#!/bin/bash
set -e

docker build -t localhost:5000/app-server:latest ./server_image
docker push localhost:5000/app-server:latest

kubectl apply -f k8s/minio.yaml
kubectl apply -f k8s/server.yaml
