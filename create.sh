#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

image=localhost:5000/notes-server:1
if ! curl -fsS http://localhost:5000/v2/ >/dev/null 2>&1; then
    if docker container inspect notes-registry >/dev/null 2>&1; then
        docker start notes-registry
    else
        docker run -d --name notes-registry -p 127.0.0.1:5000:5000 registry:2
    fi
    curl -fsS --retry 15 --retry-connrefused http://localhost:5000/v2/ >/dev/null
fi

docker build -t "$image" server_image
docker push "$image"
sudo k3s ctr -n k8s.io images pull --plain-http "$image"

if ! kubectl get secret notes-minio-login >/dev/null 2>&1; then
    kubectl create secret generic notes-minio-login \
        --from-literal=MINIO_ROOT_USER=student \
        --from-literal=MINIO_ROOT_PASSWORD="$(openssl rand -hex 16)"
fi

kubectl apply -f k8s/minio-service.yaml
kubectl apply -f k8s/minio.yaml
kubectl rollout status statefulset/minio --timeout=5m
kubectl apply -f k8s/pod.yaml
kubectl apply -f k8s/notes-service.yaml
kubectl rollout restart deployment/notes
kubectl rollout status deployment/notes --timeout=3m

# На узле K3s перенаправляем localhost:7272 в NodePort.
node_ip=$(kubectl get nodes -o jsonpath='{.items[0].status.addresses[?(@.type=="InternalIP")].address}')
if docker container inspect notes-port >/dev/null 2>&1; then
    docker start notes-port
else
    docker run -d --name notes-port --network host alpine/socat \
        TCP4-LISTEN:7272,bind=127.0.0.1,reuseaddr,fork "TCP4:$node_ip:30727"
fi
