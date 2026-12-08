# Deployment Instructions

## Prerequisites

- [kind](https://kind.sigs.k8s.io/) installed
- [kubectl](https://kubernetes.io/docs/tasks/tools/) installed
- Docker running

## Deploy to Kubernetes

Run the bootstrap script:
```bash
bash bootstrap.sh
```

Or manually step by step:
```bash
kind create cluster --config cluster.yml

# MySQL namespace and resources
kubectl apply -f .infrastructure/mysql-namespace.yml
kubectl apply -f .infrastructure/mysql-secret.yml
kubectl apply -f .infrastructure/mysql-configMap.yml
kubectl apply -f .infrastructure/mysql-service.yml
kubectl apply -f .infrastructure/statefulSet.yml

# Todoapp namespace and resources
kubectl apply -f .infrastructure/namespace.yml
kubectl apply -f .infrastructure/configMap.yml
kubectl apply -f .infrastructure/secret.yml
kubectl apply -f .infrastructure/pv.yml
kubectl apply -f .infrastructure/pvc.yml
kubectl apply -f .infrastructure/deployment.yml
kubectl apply -f .infrastructure/clusterIp.yml
kubectl apply -f .infrastructure/nodeport.yml
kubectl apply -f .infrastructure/hpa.yml
```

## Validate App is Running

Check all pods are running:
```bash
kubectl get pods -n todoapp
kubectl get pods -n mysql
```

Expected: all pods in `Running` status. MySQL StatefulSet should show 3 pods: `mysql-0`, `mysql-1`, `mysql-2`.

Access the app via port-forward:
```bash
kubectl port-forward -n todoapp service/todoapp-service 8080:80
```

Then open: http://localhost:8080

## Validate MySQL StatefulSet

Check StatefulSet status:
```bash
kubectl get statefulset -n mysql
```

Verify MySQL is initialized with the correct database:
```bash
kubectl exec -it mysql-0 -n mysql -- mysql -u root -p
```

Inside MySQL:
```sql
SHOW DATABASES;
USE app_db;
SHOW TABLES;
```

Expected: `app_db` database exists.

## Validate App Connects to MySQL

Check that DB connection ENV variables are injected into the todoapp pod:
```bash
kubectl exec -it -n todoapp deployment/todoapp -- env | grep DB_
```

Expected output:
```
DB_NAME=app_db
DB_USER=app_user
DB_PASSWORD=1234
DB_HOST=mysql-0.mysql.mysql.svc.cluster.local
```

## Validate Secret is Mounted as Files

Exec into the todoapp pod:
```bash
kubectl exec -it -n todoapp deployment/todoapp -- sh
```

Check secret files:
```bash
ls /app/secrets
```

Expected:
```
HOST
NAME
MYSQL_PASSWORD
MYSQL_ROOT_PASSWORD
MYSQL_USER
PASSWORD
SECRET_KEY
USER
```

Verify content:
```bash
cat /app/secrets/HOST
```

Expected: `mysql-0.mysql.mysql.svc.cluster.local`
