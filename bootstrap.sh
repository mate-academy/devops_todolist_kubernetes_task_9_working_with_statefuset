#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

cluster=mate-todo-statefulset
image=todoapp:statefulset
manifests=.infrastructure
config=$(mktemp)
trap 'rm -f "$config"' EXIT
k=(kubectl --kubeconfig "$config" --context "kind-$cluster")

# kind refuses to create a cluster if this name is already in use.
kind create cluster --name "$cluster" --config cluster.yml --kubeconfig "$config" --wait 5m
docker build -t "$image" src
kind load docker-image "$image" --name "$cluster"

"${k[@]}" apply -f "$manifests/namespace.yml"
password=$(openssl rand -hex 24)
"${k[@]}" -n mysql create secret generic mysql-credentials \
  --from-literal=MYSQL_ROOT_PASSWORD="$(openssl rand -hex 24)" \
  --from-literal=MYSQL_USER=todoapp --from-literal=MYSQL_PASSWORD="$password"
"${k[@]}" -n todoapp create secret generic db-connection \
  --from-literal=NAME=tododb --from-literal=USER=todoapp \
  --from-literal=PASSWORD="$password" --from-literal=HOST=mysql-0.mysql.mysql.svc.cluster.local
"${k[@]}" -n mysql create configmap mysql-init --from-file="$manifests/init.sql"
"${k[@]}" apply -f "$manifests/statefulSet.yml"
"${k[@]}" -n mysql rollout status statefulset/mysql --timeout=20m

"${k[@]}" apply -f "$manifests/secret.yml" -f "$manifests/confgiMap.yml"
"${k[@]}" apply -f "$manifests/deployment.yml" -f "$manifests/clusterIp.yml"
"${k[@]}" -n todoapp rollout status deployment/todoapp --timeout=5m
