#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"

if ! docker container inspect hw-registry >/dev/null 2>&1; then
    docker run -d --name hw-registry -p 127.0.0.1:5000:5000 registry:2
else
    docker start hw-registry
fi

curl -fsS --retry 5 --retry-connrefused -o /dev/null http://127.0.0.1:5000/v2/
docker build -t localhost:5000/notes-api:latest server_image
docker push localhost:5000/notes-api:latest

kubectl apply -f k8s/minio.yaml
if ! kubectl rollout status statefulset/minio --timeout=5m; then
    kubectl describe pod minio-0
    exit 1
fi
kubectl apply -f k8s/server.yaml
# При повторной сборке тег latest остаётся тем же.
kubectl rollout restart deployment/notes-api
kubectl rollout status deployment/notes-api --timeout=180s
