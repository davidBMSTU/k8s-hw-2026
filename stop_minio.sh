#!/usr/bin/env bash
set -eu
kubectl delete pod minio-0
kubectl rollout status statefulset/minio --timeout=180s