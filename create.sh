#!/usr/bin/env bash
set -e

cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

docker start p03-registry || docker run -d --name p03-registry --restart unless-stopped \
    -p 127.0.0.1:5000:5000 \
    -v p03-registry-data:/var/lib/registry registry:3

docker build -t localhost:5000/p03-webserver:lab server_image
docker push localhost:5000/p03-webserver:lab
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/secret.yaml
kubectl apply -f k8s/minio.yaml
kubectl apply -f k8s/webserver.yaml
kubectl -n p03 rollout restart deployment/webserver
