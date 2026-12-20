#!/bin/bash
set -eu
cd "$(dirname "$0")"

docker start kub-hw-registry 2>/dev/null ||
    docker run -d --name kub-hw-registry -p 127.0.0.1:5000:5000 registry:2

image=127.0.0.1:5000/notes:latest
docker build -t "$image" server_image
docker push "$image"

kubectl apply -f k8s/minio.yaml
kubectl rollout status statefulset/minio --timeout=180s
if kubectl get deployment server >/dev/null 2>&1; then
    kubectl rollout restart deployment/server
fi
kubectl apply -f k8s/server.yaml
kubectl rollout status deployment/server --timeout=180s
curl -fs --retry 5 --retry-all-errors --retry-delay 1 -X OPTIONS http://localhost:7272/
kubectl get pods
