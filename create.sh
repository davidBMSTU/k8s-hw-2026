#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NAMESPACE="file-storage"
REGISTRY="${REGISTRY:-localhost:5000}"
REGISTRY_SCHEME="${REGISTRY_SCHEME:-http}"
IMAGE_NAME="${IMAGE_NAME:-cloud-file-server}"
IMAGE_TAG="${IMAGE_TAG:-1.0}"
IMAGE="${REGISTRY}/${IMAGE_NAME}:${IMAGE_TAG}"
HEALTH_URL="http://127.0.0.1:7272"

for command in docker kubectl curl; do
  command -v "$command" >/dev/null 2>&1 || {
    echo "ERROR: required command '$command' was not found" >&2
    exit 1
  }
done

if ! docker info >/dev/null 2>&1; then
  echo "ERROR: Docker daemon is not available" >&2
  exit 1
fi

if ! kubectl cluster-info >/dev/null 2>&1; then
  echo "ERROR: kubectl cannot connect to the Kubernetes cluster" >&2
  exit 1
fi

REGISTRY_URL="${REGISTRY_SCHEME}://${REGISTRY}"
if ! curl --connect-timeout 3 --max-time 5 -fsS "${REGISTRY_URL}/v2/" >/dev/null; then
  echo "ERROR: registry ${REGISTRY_URL} is not reachable." >&2
  echo "Start/configure a local registry or set REGISTRY to its reachable address." >&2
  exit 1
fi

echo "==> Building ${IMAGE}"
docker build -t "$IMAGE" "$ROOT_DIR/server_image"

echo "==> Pushing image to ${REGISTRY}"
docker push "$IMAGE"

echo "==> Applying Kubernetes resources"
kubectl apply -f "$ROOT_DIR/k8s/00-namespace.yaml"
kubectl apply -f "$ROOT_DIR/k8s/01-minio-secret.yaml"
kubectl apply -f "$ROOT_DIR/k8s/02-minio-headless-service.yaml"
kubectl apply -f "$ROOT_DIR/k8s/03-minio-service.yaml"
kubectl apply -f "$ROOT_DIR/k8s/04-minio-statefulset.yaml"

echo "==> Waiting for MinIO StatefulSet"
kubectl rollout status statefulset/minio -n "$NAMESPACE" --timeout=240s

kubectl apply -f "$ROOT_DIR/k8s/05-file-server-deployment.yaml"
kubectl apply -f "$ROOT_DIR/k8s/06-file-server-service.yaml"
kubectl set image deployment/file-server "file-server=${IMAGE}" -n "$NAMESPACE"

echo "==> Waiting for HTTP Deployment"
kubectl rollout status deployment/file-server -n "$NAMESPACE" --timeout=240s
kubectl get pods -n "$NAMESPACE" -o wide

mkdir -p "$ROOT_DIR/.run"
PID_FILE="$ROOT_DIR/.run/file-server-port-forward.pid"
LOG_FILE="$ROOT_DIR/.run/file-server-port-forward.log"

if curl --connect-timeout 1 --max-time 2 -fsS "${HEALTH_URL}/health/live" >/dev/null 2>&1; then
  echo "==> HTTP endpoint is already responding at ${HEALTH_URL}"
else
  if [[ -f "$PID_FILE" ]]; then
    OLD_PID="$(cat "$PID_FILE" 2>/dev/null || true)"
    if [[ -n "$OLD_PID" ]] && kill -0 "$OLD_PID" 2>/dev/null; then
      kill "$OLD_PID" 2>/dev/null || true
    fi
    rm -f "$PID_FILE"
  fi

  echo "==> Starting port-forward: ${HEALTH_URL} -> Service/file-server:80"
  nohup kubectl port-forward --address 127.0.0.1 -n "$NAMESPACE" svc/file-server 7272:80 \
    >"$LOG_FILE" 2>&1 < /dev/null &
  PF_PID=$!
  echo "$PF_PID" > "$PID_FILE"

  READY=0
  for _ in $(seq 1 30); do
    if curl --connect-timeout 1 --max-time 2 -fsS "${HEALTH_URL}/health/live" >/dev/null 2>&1; then
      READY=1
      break
    fi
    if ! kill -0 "$PF_PID" 2>/dev/null; then
      break
    fi
    sleep 1
  done

  if [[ "$READY" -ne 1 ]]; then
    echo "ERROR: port-forward did not become ready. Log follows:" >&2
    cat "$LOG_FILE" >&2 || true
    exit 1
  fi
fi

echo "==> Ready: ${HEALTH_URL}"
echo "==> MinIO Console: run 'kubectl port-forward -n ${NAMESPACE} svc/minio 9001:9001' and open http://localhost:9001"
