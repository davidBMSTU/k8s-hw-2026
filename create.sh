#!/bin/bash
set -e

docker build -t 127.0.0.1:5000/file-server:v1 server_image
docker push 127.0.0.1:5000/file-server:v1

kubectl apply -f k8s/pod.yaml

kubectl get pods
