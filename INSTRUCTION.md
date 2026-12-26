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
kubectl apply -f .infrastructure/secret.yml
kubectl apply -f .infrastructure/configmap-init.yml
kubectl apply -f .infrastructure/headless-service.yml
kubectl apply -f .infrastructure/statefulSet.yml
kubectl create namespace mateapp
kubectl apply -f .infrastructure/configMap.yml
kubectl apply -f .infrastructure/secret.yml
kubectl apply -f .infrastructure/secret-app.yml
kubectl apply -f .infrastructure/pv.yml
kubectl apply -f .infrastructure/pvc.yml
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

Expected: 3 pods `mysql-0`, `mysql-1`, `mysql-2` running, headless Service `mysql-headless` present, PVCs bound.

Check MySQL initialization (password expanded inside the pod):

```bash
kubectl exec -n mysql mysql-0 -- sh -c 'mysql -u root -p"$MYSQL_ROOT_PASSWORD" -e "SHOW DATABASES;"'
```

Expected: database `todoapp` exists.

Alternatively, retrieve the password from the Secret on the host:

```bash
ROOT_PASSWORD=$(kubectl get secret -n mysql mysql-secret -o jsonpath='{.data.MYSQL_ROOT_PASSWORD}' | base64 -d)
kubectl exec -n mysql mysql-0 -- mysql -u root -p"$ROOT_PASSWORD" -e "SHOW DATABASES;"
```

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

## Validate Secret Values in the App

```bash
kubectl exec -n mateapp <pod-name> -- env | grep -E "NAME|USER|PASSWORD|HOST"
```

Expected: values from `todoapp-db-secret`, with `HOST` pointing to `mysql-0.mysql-headless.mysql.svc.cluster.local`.
