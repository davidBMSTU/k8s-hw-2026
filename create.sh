#!/usr/bin/env bash
# usage: ./create.sh
set -euo pipefail
cd "$(dirname "$0")"

IMAGE=localhost:5000/lab-server:1.0

# port 7272 is outside the default NodePort range 30000-32767
if ! grep -rqs service-node-port-range /etc/rancher/k3s /etc/systemd/system/k3s.service; then
  echo "== Adding port 7272 to the NodePort range of K3s"
  sudo mkdir -p /etc/rancher/k3s/config.yaml.d
  echo "service-node-port-range: 7272-32767" | sudo tee /etc/rancher/k3s/config.yaml.d/node-port.yaml
  sudo systemctl restart k3s
fi

echo "== Local registry"
if ! curl -sf http://localhost:5000/v2/ >/dev/null; then
  docker start registry 2>/dev/null \
    || docker run -d --name registry --restart always -p 127.0.0.1:5000:5000 registry:2
fi

echo "== Server image"
docker build -t "$IMAGE" server_image
docker push "$IMAGE"

echo "== Kubernetes resources"
kubectl apply -f k8s/minio.yaml
kubectl apply -f k8s/server.yaml
kubectl rollout status statefulset/minio
kubectl rollout status deployment/lab-server
kubectl get pods
