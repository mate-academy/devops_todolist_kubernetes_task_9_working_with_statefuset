#!/bin/bash
set -e

kind create cluster --config cluster.yml

docker build -t todoapp:4.0.0 src
kind load docker-image todoapp:4.0.0

kubectl apply -f .infrastructure/namespace.yml
kubectl apply -f .infrastructure/secret.yml
kubectl apply -f .infrastructure/configMap.yml
kubectl apply -f .infrastructure/mysql-init-configmap.yml

kubectl apply -f .infrastructure/headless-service.yml
kubectl apply -f .infrastructure/pv.yml
kubectl apply -f .infrastructure/pvc.yml
kubectl apply -f .infrastructure/statefulSet.yml
kubectl rollout status statefulset/mysql -n mysql --timeout=300s


kubectl apply -f .infrastructure/deployment.yml
kubectl apply -f .infrastructure/clusterIp.yml
kubectl apply -f .infrastructure/nodeport.yml
kubectl apply -f .infrastructure/hpa.yml