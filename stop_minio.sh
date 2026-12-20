#!/bin/bash
set -eu

kubectl delete pod minio-0
kubectl wait --for=create pod/minio-0 --timeout=120s
kubectl wait --for=condition=Ready pod/minio-0 --timeout=120s
