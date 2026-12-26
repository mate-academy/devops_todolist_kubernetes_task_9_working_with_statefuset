#!/bin/bash

set -e

echo "Creating Kind cluster..."
kind create cluster --config cluster.yml --name todoapp-cluster

echo "Applying MySQL namespace..."
kubectl apply -f .infrastructure/namespace.yml

echo "Applying MySQL resources..."
kubectl apply -f .infrastructure/secret.yml
kubectl apply -f .infrastructure/configmap-init.yml
kubectl apply -f .infrastructure/headless-service.yml
kubectl apply -f .infrastructure/statefulSet.yml

echo "Waiting for MySQL pods..."
kubectl wait --for=condition=Ready pod/mysql-0 -n mysql --timeout=180s

echo "Applying ToDo app namespace..."
kubectl create namespace mateapp --dry-run=client -o yaml | kubectl apply -f -

echo "Applying ToDo app resources..."
kubectl apply -f .infrastructure/configMap.yml
kubectl apply -f .infrastructure/secret.yml
kubectl apply -f .infrastructure/secret-app.yml
kubectl apply -f .infrastructure/pv.yml
kubectl apply -f .infrastructure/pvc.yml
kubectl apply -f .infrastructure/deployment.yml
kubectl apply -f .infrastructure/hpa.yml

echo "Waiting for ToDo app..."
kubectl wait --for=condition=Available deployment/todoapp -n mateapp --timeout=120s

echo "Deployment complete."
