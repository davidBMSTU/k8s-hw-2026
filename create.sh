#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

# Assumes a single-node K3s cluster configured for port 7272 and HTTP registry.
if ! curl -fsS --max-time 3 http://127.0.0.1:5000/v2/ >/dev/null; then
    if docker container inspect hw3-registry >/dev/null 2>&1; then
        docker start hw3-registry >/dev/null
    else
        docker run -d --restart unless-stopped --name hw3-registry \
            -p 127.0.0.1:5000:5000 registry:2 >/dev/null
    fi
fi
for i in {1..20}; do
    if curl -fsS --max-time 2 http://127.0.0.1:5000/v2/ >/dev/null 2>&1; then
        break
    fi
    sleep 1
done
curl -fsS http://127.0.0.1:5000/v2/ >/dev/null

docker build -t 127.0.0.1:5000/hw3-file-server:v1 server_image
docker push 127.0.0.1:5000/hw3-file-server:v1

kubectl apply -f k8s/secret.yaml
kubectl apply -f k8s/minio-service.yaml
kubectl apply -f k8s/minio-statefulset.yaml
kubectl apply -f k8s/server-deployment.yaml
kubectl apply -f k8s/server-service.yaml
# Re-create server Pods on repeated runs so the updated tag is pulled.
kubectl -n default rollout restart deployment/file-server
kubectl -n default rollout status statefulset/minio --timeout=300s
kubectl -n default rollout status deployment/file-server --timeout=300s
kubectl -n default get pods
