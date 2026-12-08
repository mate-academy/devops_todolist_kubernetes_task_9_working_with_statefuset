#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"
CLUSTER_NAME="${CLUSTER_NAME:-todoapp}"
for tool in docker kind kubectl; do
  command -v "$tool" >/dev/null || { echo "Install $tool before running bootstrap.sh" >&2; exit 1; }
done
docker info >/dev/null

CLUSTERS=$(kind get clusters)
if ! grep -Fxq "$CLUSTER_NAME" <<< "$CLUSTERS"; then
  kind create cluster --name "$CLUSTER_NAME" --config cluster.yml --wait 180s
fi
# Always target this exercise's cluster, regardless of the current kubectl context.
kind export kubeconfig --name "$CLUSTER_NAME"
KUBECTL=(kubectl --context "kind-$CLUSTER_NAME")

docker build -t todoapp:statefulset src
kind load docker-image todoapp:statefulset --name "$CLUSTER_NAME"

"${KUBECTL[@]}" apply -f .infrastructure/namespace.yml
"${KUBECTL[@]}" apply -f .infrastructure/secret.yml
"${KUBECTL[@]}" -n mysql create configmap mysql-init \
  --from-file=init.sql=.infrastructure/init.sql --dry-run=client -o yaml \
  | "${KUBECTL[@]}" apply -f -
"${KUBECTL[@]}" apply -f .infrastructure/statefulSet.yml
"${KUBECTL[@]}" -n mysql rollout status statefulset/mysql --timeout=600s

"${KUBECTL[@]}" apply -f .infrastructure/deployment.yml \
  -f .infrastructure/clusterIp.yml -f .infrastructure/nodeport.yml
# Pick up a rebuilt local image on subsequent bootstrap runs.
"${KUBECTL[@]}" -n todoapp rollout restart deployment/todoapp
"${KUBECTL[@]}" -n todoapp rollout status deployment/todoapp --timeout=300s

echo "ToDo app is ready at http://localhost:30007"
