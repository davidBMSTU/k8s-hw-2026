#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

sudo docker inspect registry >/dev/null 2>&1 || \
  sudo docker run -d --restart=always -p 5000:5000 --name registry registry:2

sudo docker build -t localhost:5000/file-server:latest server_image
sudo docker push localhost:5000/file-server:latest

K="sudo k3s kubectl"
$K apply -f k8s/pod.yaml
$K rollout status statefulset/minio --timeout=180s
$K apply -f k8s/server.yaml
$K rollout status deployment/file-server --timeout=180s
$K get pods