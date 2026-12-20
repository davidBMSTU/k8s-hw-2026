#!/usr/bin/env bash
set -euo pipefail

root=()
if (( EUID != 0 )); then
    root=(sudo)
fi

"${root[@]}" k3s kubectl --namespace default delete pod minio-0 --ignore-not-found
