#!/usr/bin/env bash
set -euo pipefail
sudo k3s kubectl delete pod minio-0
