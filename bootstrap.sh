#!/bin/bash
set -e

# 1. Кластер
kind create cluster --config cluster.yml

# 2. MySQL (StatefulSet)
kubectl create namespace mysql --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -f .infrastructure/sqlSecret.yml
kubectl apply -f .infrastructure/configMapSQL.yml
kubectl apply -f .infrastructure/services.yml
kubectl apply -f .infrastructure/statefulSet.yml
kubectl rollout status statefulset/mysql -n mysql --timeout=600s

# 3. ToDo app
kubectl apply -f .infrastructure/namespace.yml
kubectl apply -f .infrastructure/secret.yml
kubectl apply -f .infrastructure/dbSecret.yml
kubectl apply -f .infrastructure/configMap.yml
kubectl apply -f .infrastructure/pv.yml
kubectl apply -f .infrastructure/pvc.yml
kubectl apply -f .infrastructure/deployment.yml
kubectl apply -f .infrastructure/clusterIp.yml
kubectl apply -f .infrastructure/nodeport.yml
kubectl apply -f .infrastructure/hpa.yml
