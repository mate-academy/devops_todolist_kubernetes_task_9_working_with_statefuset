#!/bin/bash

set -e

# Run this script from the project root.
kind_cluster_names="$(kind get clusters)"

if ! printf '%s\n' "$kind_cluster_names" | grep -Fxq 'kind'; then
    kind create cluster --name kind --config cluster.yml --wait 120s
fi

kubectl config use-context kind-kind
kubectl cluster-info
kubectl wait --for=condition=Ready nodes --all --timeout=120s

# ---------- Namespaces
kubectl apply -f ./.infrastructure/st-namespace.yml
kubectl apply -f ./.infrastructure/namespace.yml

# ---------- Mysql

kubectl apply -f ./.infrastructure/st-service.yml
kubectl apply -f ./.infrastructure/st-secret.yml
kubectl apply -f ./.infrastructure/st-configMap.yml
kubectl apply -f ./.infrastructure/statefulSet.yml

kubectl rollout status statefulset/mysql -n mysql --timeout=300s


# ---------- Application

kubectl apply -f ./.infrastructure/configMap.yml
kubectl apply -f ./.infrastructure/secret.yml

kubectl apply -f ./.infrastructure/clusterIp.yml
#kubectl apply -f ./.infrastructure/hpa.yml
kubectl apply -f ./.infrastructure/nodeport.yml

kubectl apply -f ./.infrastructure/pv.yml
kubectl apply -f ./.infrastructure/pvc.yml

kubectl apply -f ./.infrastructure/deployment.yml