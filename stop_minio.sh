#!/bin/bash
set -e

kubectl delete pod minio-0
kubectl rollout status statefulset/minio --timeout=180s
kubectl get pods
