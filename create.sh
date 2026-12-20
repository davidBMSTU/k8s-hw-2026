#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

root=()
if (( EUID != 0 )); then
    root=(sudo)
fi
docker_cmd=("${root[@]}" docker)
kubectl_cmd=("${root[@]}" k3s kubectl --namespace default)

registry=127.0.0.1:5000
registry_container=k8s-hw-registry
registry_image=public.ecr.aws/docker/library/registry:3.1.2
server_image="$registry/k8s-hw-server:dev"
minio_tag=RELEASE.2025-09-07T16-13-09Z
minio_source="public.ecr.aws/y9w4h2u9/minio:$minio_tag"
minio_image="$registry/minio:$minio_tag"

# Reuse the local registry and its stored images on subsequent runs.
if ! curl -fsS --noproxy '*' --max-time 3 "http://$registry/v2/" >/dev/null 2>&1; then
    if "${docker_cmd[@]}" container inspect "$registry_container" >/dev/null 2>&1; then
        "${docker_cmd[@]}" start "$registry_container"
    else
        "${docker_cmd[@]}" run -d --name "$registry_container" --restart unless-stopped \
            -p "$registry:5000" -v k8s-hw-registry-data:/var/lib/registry "$registry_image"
    fi
fi
curl -fsS --noproxy '*' --max-time 5 --retry 5 --retry-connrefused \
    "http://$registry/v2/" >/dev/null

"${docker_cmd[@]}" build --pull=false -t "$server_image" ./server_image
"${docker_cmd[@]}" push "$server_image"
if ! "${docker_cmd[@]}" image inspect "$minio_source" >/dev/null 2>&1; then
    "${docker_cmd[@]}" pull "$minio_source"
fi
"${docker_cmd[@]}" tag "$minio_source" "$minio_image"
"${docker_cmd[@]}" push "$minio_image"

# Install the K3s settings for the single-node lab only when they change.
config_dir=/etc/rancher/k3s
registry_config="$config_dir/k8s-hw-registries.yaml"
server_config="$config_dir/config.yaml.d/90-k8s-hw.yaml"
temp_dir=$(mktemp -d)
trap 'rm -f -- "$temp_dir/registry.yaml" "$temp_dir/k3s.yaml"; rmdir -- "$temp_dir"' EXIT

cat > "$temp_dir/registry.yaml" <<'EOF'
mirrors:
  "127.0.0.1:5000":
    endpoint:
      - "http://127.0.0.1:5000"
EOF

cat > "$temp_dir/k3s.yaml" <<'EOF'
private-registry: /etc/rancher/k3s/k8s-hw-registries.yaml
service-node-port-range: "7272-32767"
kube-proxy-arg+:
  - "proxy-mode=iptables"
  - "nodeport-addresses=127.0.0.0/8"
EOF

if ! "${root[@]}" cmp -s "$temp_dir/registry.yaml" "$registry_config" ||
   ! "${root[@]}" cmp -s "$temp_dir/k3s.yaml" "$server_config"; then
    "${root[@]}" install -d "$config_dir/config.yaml.d"
    "${root[@]}" install -m 0644 "$temp_dir/registry.yaml" "$registry_config"
    "${root[@]}" install -m 0644 "$temp_dir/k3s.yaml" "$server_config"
    "${root[@]}" systemctl restart k3s
else
    "${root[@]}" systemctl start k3s
fi

"${kubectl_cmd[@]}" wait --for=condition=Ready node --all --timeout=120s

"${kubectl_cmd[@]}" create secret generic lab-minio-auth \
    --from-literal=root-user=lab-admin \
    --from-literal=root-password=local-lab-only \
    --dry-run=client -o yaml | "${kubectl_cmd[@]}" apply -f -

existing_server=$("${kubectl_cmd[@]}" get deployment file-server --ignore-not-found -o name)
"${kubectl_cmd[@]}" apply -f k8s/minio-service.yaml
"${kubectl_cmd[@]}" apply -f k8s/minio-statefulset.yaml
"${kubectl_cmd[@]}" apply -f k8s/server-deployment.yaml
"${kubectl_cmd[@]}" apply -f k8s/server-service.yaml

# Pull the freshly pushed image when a Deployment with the same tag already exists.
if [[ -n "$existing_server" ]]; then
    "${kubectl_cmd[@]}" rollout restart deployment/file-server
fi
"${kubectl_cmd[@]}" rollout status statefulset/minio --timeout=180s
"${kubectl_cmd[@]}" rollout status deployment/file-server --timeout=180s
"${kubectl_cmd[@]}" get pods
