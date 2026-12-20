#!/usr/bin/env bash
export KUBECONFIG="$PWD/.kubeconfig"

docker build -t localhost:5055/reports:v1 server_image
docker push localhost:5055/reports:v1

kubectl create secret generic minio --from-env-file=.minio.env --dry-run=client -o yaml | kubectl apply -f -

kubectl apply -f k8s/minio.yaml
kubectl rollout status statefulset/minio
kubectl apply -f k8s/server.yaml
kubectl rollout restart deployment/reports
kubectl rollout status deployment/reports
kubectl get pods
