#!/usr/bin/env bash
# usage: ./stop_minio.sh
set -euo pipefail

kubectl delete pod minio-0
kubectl rollout status statefulset/minio
kubectl get pods
