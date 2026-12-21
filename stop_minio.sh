#!/usr/bin/env bash
set -euo pipefail

kubectl delete pod minio-0
kubectl rollout status statefulset/minio --timeout=120s