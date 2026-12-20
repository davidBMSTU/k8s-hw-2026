#!/usr/bin/env bash
set -e
# Удаляем MinIO pod
kubectl delete pod minio-0

# Ждём, пока StatefulSet не создаст новый
kubectl wait --for=condition=Ready pod/minio-0 --timeout=120s
