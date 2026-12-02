# MySQL StatefulSet and Django ToDo Deployment Instructions

## 1. Overview

This guide explains how to deploy and validate a MySQL StatefulSet used by the Django ToDo application.

The deployment uses:

- MySQL image: `mysql:8.0`
- MySQL namespace: `mysql`
- StatefulSet name: `mysql`
- MySQL Pods: `mysql-0`, `mysql-1`, and `mysql-2`
- Database name: `tododb`
- Django ToDo namespace: `todoapp`
- Django ToDo image: `zhekul/todoapp:3.5.1`, published on Docker Hub
- Browser URL: http://localhost:30007/

Django connects specifically to `mysql-0` through:

```text
mysql-0.mysql.mysql.svc.cluster.local:3306
```

The StatefulSet creates three MySQL instances with separate persistent volumes. It does not configure MySQL data replication. The application uses the database on `mysql-0`.

## 2. Manifest Files

All manifests below are located in `.infrastructure/`.

| File | Purpose                                                                                                                                                   |
| --- |-----------------------------------------------------------------------------------------------------------------------------------------------------------|
| `st-namespace.yml` | Creates the `mysql` namespace.                                                                                                                            |
| `st-secret.yml` | Creates the `mysql-secrets` Secret containing `MYSQL_ROOT_PASSWORD`, `MYSQL_USER`, and `MYSQL_PASSWORD`.                                                  |
| `st-configMap.yml` | Creates `mysql-config`. Its `init.sql` grants the application user privileges on `tododb`. The SQL file is mounted into `/docker-entrypoint-initdb.d`.    |
| `st-service.yml` | Creates the headless Service `mysql`, with `clusterIP: None` and port `3306`, providing stable DNS names for the MySQL Pods.                              |
| `statefulSet.yml` | Creates three MySQL Pods, reads credentials from `mysql-secrets`, sets `MYSQL_DATABASE=tododb`, and configures probes, resources, and persistent storage. |
| `namespace.yml` | Creates the `todoapp` namespace.                                                                                                                          |
| `secret.yml` | Creates `app-secret` in `todoapp`, supplying Django with `SECRET_KEY`, `NAME`, `USER`, `PASSWORD`, and `HOST`.                                            |
| `configMap.yml` | Supplies `PYTHONUNBUFFERED` through `app-config`.                                                                                                         |
| `deployment.yml` | Runs `zhekul/todoapp:3.5.1`, passes environment variables to Django, and configures probes and mounts.                                                    |
| `clusterIp.yml` | Creates the internal application Service `todoapp-service`: port `80` forwards to container port `8080`.                                                  |
| `nodeport.yml` | Creates `todoapp-nodeport`, exposing the application through NodePort `30007`.                                                                            |
| `pv.yml` and `pvc.yml` | Provide the existing application volume mounted at `/app/data`. This is separate from MySQL storage.                                                      |

The MySQL StatefulSet configures the following resources **per Pod**:

| Resource | Request | Limit |
| --- | --- | --- |
| CPU | `500m` | `1000m` |
| Memory | `1Gi` | `1.5Gi` |

Both `livenessProbe` and `readinessProbe` use `mysqladmin ping` over the MySQL socket. They check server availability; the SQL checks below also validate authentication and database access.

The `volumeClaimTemplates` section requests one `2Gi`, `ReadWriteOnce` volume per Pod. MySQL data is mounted at `/var/lib/mysql`.

## 3. Database Configuration

MySQL reads its credentials from `st-secret.yml`. The database name `tododb` is set through `MYSQL_DATABASE` in `statefulSet.yml`.

Django reads its database settings from the application Secret in `secret.yml`:

| Django environment variable | Meaning |
| --- | --- |
| `NAME` | Database name; must match `tododb`. |
| `USER` | Must match `MYSQL_USER`. |
| `PASSWORD` | Must match `MYSQL_PASSWORD`. |
| `HOST` | Must identify `mysql-0.mysql.mysql.svc.cluster.local`. |

The Secrets are separate because the application and MySQL run in different namespaces. Do not print or include their values in validation output.

Django uses `django.db.backends.mysql`. The application image includes the MySQL driver and runs migrations before starting the web server:

```text
python manage.py migrate --noinput
    -> python manage.py runserver 0.0.0.0:8080
```

MySQL creates the database and user during initial database setup. Django migrations create the application tables.

Initialization scripts and initial credentials are applied when MySQL initializes an empty data directory. Reusing an existing PVC does not rerun initialization or replace existing database credentials.

## 4. Prepare the Cluster

Run commands from the project root. Docker, `kind`, and `kubectl` must be available.

The bootstrap script checks whether a kind cluster named `kind` exists. If it is missing, the script creates it from `cluster.yml` using `--wait 120s`. If the cluster already exists, it is reused without changing its configuration.

The script then selects the `kind-kind` context, checks access to the Kubernetes API, and waits for all nodes to become `Ready` before applying resources. Reusing an existing cluster does not prove that it was created from the current `cluster.yml`.

To inspect the available clusters and contexts before deployment:

```bash
kind get clusters
kubectl config get-contexts
```

If the `kind` cluster exists but its context is missing, restore its kubeconfig before running the script:

```bash
kind export kubeconfig --name kind
```

The cluster must have working persistent volume provisioning for the MySQL PVCs. The supplied `cluster.yml` includes the port mapping required for browser access on port `30007`.

Namespaces are declared in the manifests. There is no need to change the default namespace; validation commands explicitly use `-n mysql` or `-n todoapp`.

## 5. Deploy the Resources

The deployment sequence is collected in `bootstrap.sh`. Run it from the project root:

```bash
bash bootstrap.sh
```

The current script contains:

```bash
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
```

After preparing the cluster and namespaces, the script applies the MySQL resources and waits for the StatefulSet rollout to complete using `kubectl rollout status statefulset/mysql -n mysql --timeout=300s`. Only then does it apply the Django application resources. No manual insertion of this readiness check is required.

Because the script uses `set -e`, a failed command or readiness timeout stops deployment before later commands run. Inspect the Pods and events, resolve the cause, and rerun the script. After the script finishes, use the application rollout check in Section 7 to confirm that Django is ready.

HPA deployment is currently commented out in the script.

## 6. Validate MySQL

### Pods and StatefulSet

```bash
kubectl get statefulset mysql -n mysql
kubectl get pods -n mysql -l app=mysql -o wide
kubectl rollout status statefulset/mysql -n mysql --timeout=300s
```

Expected results:

- The StatefulSet shows `3/3` ready replicas.
- `mysql-0`, `mysql-1`, and `mysql-2` are `Running` and `1/1` ready.
- Restart counts do not keep increasing.

### Persistent storage

```bash
kubectl get pvc -n mysql
```

Expected claims: `data-mysql-0`, `data-mysql-1`, and `data-mysql-2`. Each should be `Bound` with `2Gi` capacity.

### Headless Service and endpoints

```bash
kubectl get service mysql -n mysql
kubectl get endpointslices -n mysql -l kubernetes.io/service-name=mysql
```

The Service should show `CLUSTER-IP: None` and port `3306/TCP`. For detailed endpoint readiness:

```bash
kubectl get endpointslices -n mysql -l kubernetes.io/service-name=mysql -o yaml
```

Expect an endpoint for each MySQL Pod with `conditions.ready: true`.

### Authentication and SQL queries

Check the database using the application user's credentials already supplied to the MySQL container:

```bash
kubectl exec -n mysql mysql-0 -- sh -c \
  'MYSQL_PWD="$MYSQL_PASSWORD" mysql --connect-timeout=5 \
  -u "$MYSQL_USER" -h 127.0.0.1 "$MYSQL_DATABASE" \
  -e "SELECT 1; SELECT DATABASE(); SHOW TABLES;"'
```

Expect `SELECT 1` to return `1` and the selected database to be `tododb`. Before Django migrations, the database can have no application tables. After migrations, expect tables such as `django_migrations`, `lists_todo`, and `lists_todolist`.

Repeat the command with `mysql-1` and `mysql-2` to check their authentication and databases. Application tables and records are not automatically replicated to those instances.

To validate DNS and TCP access to the application's target from another Pod:

```bash
kubectl exec -n mysql mysql-1 -- sh -c \
  'MYSQL_PWD="$MYSQL_PASSWORD" mysql --connect-timeout=5 \
  -u "$MYSQL_USER" -h mysql-0.mysql.mysql.svc.cluster.local "$MYSQL_DATABASE" \
  -e "SELECT @@hostname; SELECT 1;"'
```

The hostname should be `mysql-0`, and the query should succeed.

To check initialization and investigate failures:

```bash
kubectl logs mysql-0 -n mysql --tail=100
kubectl describe pod mysql-0 -n mysql
```

Look for the server becoming ready for connections and, on a fresh volume, execution of `init.sql`. Review logs locally before sharing them because database logs can contain sensitive information.

## 7. Validate Django ToDo

### Deployment, Pods, and migrations

```bash
kubectl get deployment todoapp -n todoapp
kubectl get pods -n todoapp -l app=todoapp -o wide
kubectl rollout status deployment/todoapp -n todoapp --timeout=300s
kubectl logs -n todoapp deployment/todoapp --tail=100
kubectl exec -n todoapp deployment/todoapp -- python manage.py showmigrations
```

Expect ready application replicas and Pods in `Running` state with `1/1` readiness. Logs should show successful migrations, or no migrations to apply, followed by server startup. Applied migrations are marked `[X]`.

Verify that Django itself uses MySQL and reaches `mysql-0`, without printing credentials:

```bash
kubectl exec -n todoapp deployment/todoapp -- python manage.py shell -c \
  'from django.db import connection; print("Backend:", connection.vendor); cursor = connection.cursor(); cursor.execute("SELECT @@hostname"); print("Database server:", cursor.fetchone()[0]); cursor.close()'
```

Expected output includes `Backend: mysql` and `Database server: mysql-0`.

### Application storage

```bash
kubectl get pv pv-data
kubectl get pvc pvc-data -n todoapp
```

Both should be `Bound`. This volume is mounted at `/app/data`; the database records are stored on the MySQL PVC, not on this application volume.

### Services and endpoints

```bash
kubectl get service todoapp-service todoapp-nodeport -n todoapp
kubectl get endpointslices -n todoapp -l kubernetes.io/service-name=todoapp-service
kubectl get endpointslices -n todoapp -l kubernetes.io/service-name=todoapp-nodeport
```

Expected routing:

| Service | Type | Routing |
| --- | --- | --- |
| `todoapp-service` | `ClusterIP` | Service port `80` to application port `8080`. |
| `todoapp-nodeport` | `NodePort` | Node port `30007` to Service port `80`, then application port `8080`. |

Both Services should have endpoints for ready application Pods. Add `-o yaml` to an EndpointSlice command to inspect its endpoint readiness.

### Browser validation

Open:

```text
http://localhost:30007/
```

1. Register an account or sign in.
2. Create a list and a task with a recognizable description.
3. Refresh the page and verify that both remain.
4. Update the task, refresh again, and verify that the change remains.
5. Confirm that Django's MySQL check above identifies `mysql-0`.

Optional HTTP checks from the host:

```bash
curl -i http://localhost:30007/api/health
curl -i http://localhost:30007/api/ready
```

Expect HTTP `200` once the application is ready. The readiness endpoint intentionally returns an error during the first 30 seconds of application startup. These endpoints do not independently prove database access; use the Django SQL check and browser workflow for that.

## 8. Final Verification

The deployment is ready for review when:

- All three MySQL Pods are ready and their PVCs are `Bound`.
- The MySQL Service is headless and exposes three ready endpoints.
- Authentication and SQL queries succeed against `mysql-0`.
- Django reads its connection settings from `app-secret` and connects to `mysql-0`.
- Django migrations are applied.
- Application Pods are ready and both application Services have ready endpoints.
- The application is reachable at http://localhost:30007/ and created records remain after refreshing the page.
