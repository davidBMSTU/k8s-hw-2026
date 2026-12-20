#!/usr/bin/env bash
set -euo pipefail
kubectl -n default delete pod minio-0
