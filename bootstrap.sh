#!/bin/bash
set -e
# Create the kind cluster if it does not exist
if ! kind get clusters | grep -q "^kind$"; then
  kind create cluster --config cluster.yml
fi

# MySQL
kubectl apply -f .infrastructure/mysql-namespace.yml
kubectl apply -f .infrastructure/mysql-secret.yml
kubectl apply -f .infrastructure/mysql-configMap.yml
kubectl apply -f .infrastructure/mysql-service.yml
kubectl apply -f .infrastructure/statefulSet.yml
kubectl rollout status statefulset/mysql -n mysql --timeout=600s

# ToDo app
kubectl apply -f .infrastructure/namespace.yml
kubectl apply -f .infrastructure/configMap.yml
kubectl apply -f .infrastructure/secret.yml
kubectl apply -f .infrastructure/pv.yml
kubectl apply -f .infrastructure/pvc.yml
kubectl apply -f .infrastructure/clusterIp.yml
kubectl apply -f .infrastructure/nodeport.yml
kubectl apply -f .infrastructure/hpa.yml
kubectl apply -f .infrastructure/deployment.yml
kubectl rollout status deployment/todoapp -n todoapp --timeout=300s

# Create tables in MySQL
kubectl exec deployment/todoapp -n todoapp -- python manage.py migrate