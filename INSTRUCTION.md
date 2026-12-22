# MySQL StatefulSet and ToDo app with a database

## Prerequisites
Docker, `kind` and `kubectl` installed. The image `arturchiknt/todoapp:5.0.0` is public on Docker Hub.

## Deploy
Run from the root of the repository (Linux, macOS, WSL or Git Bash):
```bash
bash bootstrap.sh
```
It creates the kind cluster `todoapp` from `.infrastructure/cluster.yml`, the namespaces `mysql` and `mateapp`, the MySQL Secret, the ConfigMap with `init.sql`, the MySQL StatefulSet with a headless Service, the application Secret `db-secret` and the application Deployment.

## How to validate
1. Cluster (1 control-plane and 2 workers, all `Ready`):
   ```bash
   kubectl get nodes
   ```
2. MySQL StatefulSet (3 replicas), pods, volumes and headless service:
   ```bash
   kubectl get statefulset,pods,pvc,svc -n mysql
   ```
   Expected: `mysql` is `3/3`, pods `mysql-0`, `mysql-1`, `mysql-2` are `1/1 Running`, the PVCs `data-mysql-0..2` are `Bound`, the service `mysql` has `CLUSTER-IP None`.
3. `init.sql` was executed (mounted from the ConfigMap `mysql-init` into `/docker-entrypoint-initdb.d`):
   ```bash
   kubectl exec -n mysql mysql-0 -- sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" -e "SELECT * FROM todoapp.init_check;"'
   ```
   Expected: a row with `init.sql executed`.
4. The application is running and uses `mysql-0`:
   ```bash
   kubectl get pods -n mateapp
   kubectl get secret db-secret -n mateapp -o jsonpath='{.data.HOST}' | base64 -d
   kubectl logs -n mateapp deployment/todoapp --tail=20
   ```
   Expected: the pod is `1/1 Running`, the host is `mysql-0.mysql.mysql.svc.cluster.local`, the logs show the applied Django migrations.
5. The application created its tables in the database:
   ```bash
   kubectl exec -n mysql mysql-0 -- sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" -e "SHOW TABLES FROM todoapp;"'
   ```
   Expected: `init_check` and the Django tables (`auth_user`, `django_migrations`, ...).
6. Open the app:
   ```bash
   kubectl port-forward -n mateapp deployment/todoapp 8000:8080
   ```
   Then browse http://localhost:8000/.

## Cleanup
```bash
kind delete cluster --name todoapp
```
