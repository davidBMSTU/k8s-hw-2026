#!/usr/bin/env bash
set -Eeuo pipefail

NAMESPACE="file-storage" 
POD="minio-0"
TIMEOUT_SECONDS="${TIMEOUT_SECONDS:-240}"

command -v kubectl >/dev/null 2>&1 || {
  echo "ERROR: kubectl was not found" >&2
  exit 1
}

OLD_UID="$(kubectl get pod "$POD" -n "$NAMESPACE" -o jsonpath='{.metadata.uid}')"
if [[ -z "$OLD_UID" ]]; then
  echo "ERROR: pod ${POD} was not found in namespace ${NAMESPACE}" >&2
  exit 1
fi

echo "==> Deleting MinIO Pod ${POD} (PVC is not deleted)"
kubectl delete pod "$POD" -n "$NAMESPACE" --wait=false

DEADLINE=$((SECONDS + TIMEOUT_SECONDS))
while (( SECONDS < DEADLINE )); do
  NEW_UID="$(kubectl get pod "$POD" -n "$NAMESPACE" -o jsonpath='{.metadata.uid}' 2>/dev/null || true)"
  READY="$(kubectl get pod "$POD" -n "$NAMESPACE" -o jsonpath='{.status.conditions[?(@.type=="Ready")].status}' 2>/dev/null || true)"

  if [[ -n "$NEW_UID" && "$NEW_UID" != "$OLD_UID" && "$READY" == "True" ]]; then
    echo "==> New MinIO Pod is Ready (UID changed)"
    kubectl get pod "$POD" -n "$NAMESPACE" -o wide
    exit 0
  fi
  sleep 2
done

echo "ERROR: MinIO Pod was not recreated and Ready within ${TIMEOUT_SECONDS}s" >&2
kubectl get pods -n "$NAMESPACE" -o wide >&2 || true
exit 1
