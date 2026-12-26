# ToDo App with MySQL StatefulSet

## Prerequisites
- Kind installed
- `kubectl` configured

## Deploy

```bash
chmod +x bootstrap.sh
./bootstrap.sh
```

Or apply manually:

```bash
kind create cluster --config cluster.yml --name todoapp-cluster
kubectl apply -f .infrastructure/namespace.yml
kubectl create namespace mateapp
kubectl apply -f .infrastructure/secret.yml
kubectl apply -f .infrastructure/configmap-init.yml
kubectl apply -f .infrastructure/headless-service.yml
kubectl apply -f .infrastructure/statefulset.yml
kubectl apply -f .infrastructure/secret-app.yml
kubectl apply -f .infrastructure/configMap.yml
kubectl apply -f .infrastructure/deployment.yml
kubectl apply -f .infrastructure/hpa.yml
```

## Validate MySQL StatefulSet

```bash
kubectl get statefulset -n mysql
kubectl get pods -n mysql
kubectl get svc -n mysql
kubectl get pvc -n mysql
```

Expected: 3 pods `mysql-0`, `mysql-1`, `mysql-2` running, headless Service present, PVCs bound.

Check MySQL initialization:

```bash
kubectl exec -n mysql mysql-0 -- mysql -u root -p"$MYSQL_ROOT_PASSWORD" -e "SHOW DATABASES;"
```

Expected: database `todoapp` exists (created by `init.sql`).

## Validate ToDo App Connection

```bash
kubectl get deployment -n mateapp todoapp
kubectl get pods -n mateapp -l app=todolist
```

Expected: pods `Running` and `1/1 Ready`.

Port-forward and test:

```bash
kubectl port-forward -n mateapp deployment/todoapp 8080:8000
curl -i http://localhost:8080/api/readiness/
```

Expected: HTTP `200 OK`.

## Validate Secret Mounts

```bash
kubectl exec -n mateapp <pod-name> -- env | grep -E "NAME|USER|PASSWORD|HOST"
```

Expected: values from `todoapp-db-secret`.
