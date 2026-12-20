#!/usr/bin/env bash
set -euo pipefail

K="sudo k3s kubectl"
$K delete pod minio-0

until $K get pod minio-0 >/dev/null 2>&1; do sleep 1; done
$K wait --for=condition=ready pod/minio-0 --timeout=120s
$K get pods