#!/bin/bash
set -e

# 1. Cluster
if ! kind get clusters | grep -q '^todoapp$'; then
  kind create cluster --name todoapp --config .infrastructure/cluster.yml
fi
kubectl config use-context kind-todoapp

# 2. Namespaces
kubectl apply -f .infrastructure/mysql-namespace.yml
kubectl apply -f .infrastructure/namespace.yml

# 3. MySQL
kubectl apply -f .infrastructure/mysql-secret.yml
kubectl create configmap mysql-init --from-file=init.sql=.infrastructure/init.sql -n mysql --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -f .infrastructure/statefulSet.yml
kubectl rollout status statefulset/mysql -n mysql --timeout=600s

# 4. Application
kubectl apply -f .infrastructure/db-secret.yml
kubectl apply -f .infrastructure/deployment.yml
kubectl rollout status deployment/todoapp -n mateapp --timeout=300s
