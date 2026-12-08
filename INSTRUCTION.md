# Deploy and validate the StatefulSet exercise

## Prerequisites and deployment

Install Docker (with its daemon running), kind, and kubectl. Allow Docker at
least 4 CPUs and 6 GiB of memory for the three-node cluster and three MySQL
instances. Run these commands from the repository root:

```bash
export CLUSTER_NAME="${CLUSTER_NAME:-todoapp}"
chmod +x bootstrap.sh
./bootstrap.sh
kubectl config use-context "kind-${CLUSTER_NAME}"
```

The script creates the cluster from `cluster.yml`, builds the app image, loads
it into every kind node, creates both namespaces and Secrets, generates the
`mysql-init` ConfigMap from `.infrastructure/init.sql`, then deploys MySQL and
the app in order. It waits for both workloads. Subsequent runs reuse the
cluster and rebuild/restart the app. To choose another cluster name, run
`export CLUSTER_NAME=another-name` before the commands above (port 30007 must be
free). Keep this variable set to the selected name for validation and cleanup;
if you open a new terminal, export the same name again before continuing.

The committed Secret values are local exercise credentials. The MySQL user and
password must match `USER` and `PASSWORD` in the app Secret; `NAME` and
`MYSQL_DATABASE` must match the database initialized by `init.sql`. For existing
PVCs, changing Secrets does not change MySQL users or passwords. Update those
inside MySQL or recreate the disposable cluster. The SQL initialization runs
only when a pod's data directory is empty.

## Inspect the database resources

```bash
kubectl -n mysql get statefulset,pods,pvc
kubectl -n mysql get service mysql -o wide
kubectl -n mysql get configmap mysql-init -o yaml
kubectl -n mysql exec mysql-0 -- cat /docker-entrypoint-initdb.d/init.sql
kubectl -n mysql exec mysql-0 -- sh -c \
  'MYSQL_PWD="$MYSQL_PASSWORD" mysql -u "$MYSQL_USER" -D tododb -e "SHOW TABLES;"'
```

Expect `mysql-0`, `mysql-1`, and `mysql-2` to be Ready, three Bound claims
(`data-mysql-0` through `data-mysql-2`), and a Service with `CLUSTER-IP: None`.
The database should contain Django tables after the app starts.

These are three independent MySQL instances, each with its own persistent
volume. StatefulSet replicas do not configure MySQL replication or automatic
failover. The app always uses `mysql-0.mysql.mysql.svc.cluster.local` through
the headless Service, even though it runs in the separate `todoapp` namespace.
kind provides the `standard` StorageClass for local dynamic provisioning.

## Verify the application and database routing

Open <http://localhost:30007>, register an account, and create a to-do list.
The following checks can also be run from a terminal:

```bash
kubectl -n todoapp get deployment,pods,service
curl --fail http://localhost:30007/api/health
curl --fail http://localhost:30007/api/ready
kubectl -n todoapp exec deployment/todoapp -- python manage.py shell -c \
  'from django.db import connection; print(connection.settings_dict["HOST"]); cursor = connection.cursor(); cursor.execute("SELECT @@hostname, DATABASE()"); print(cursor.fetchone())'
```

Expect HTTP 200 from both probes, the configured DNS name, and
`('mysql-0', 'tododb')`. Readiness runs `SELECT 1` and returns 503 if the database
is unavailable; liveness remains independent of the database.

## Verify persistence after a pod restart

Create a list with a recognizable title through the UI, or insert one through
the API (anonymous creation is supported by this starter application):

```bash
curl --fail -X POST http://localhost:30007/api/todolists/ \
  -H 'Content-Type: application/json' \
  -d '{"title":"statefulset-persistence-check","todos":[]}'
kubectl -n mysql exec mysql-0 -- sh -c \
  'MYSQL_PWD="$MYSQL_PASSWORD" mysql -u "$MYSQL_USER" -D tododb -e "SELECT title FROM lists_todolist;"'
kubectl -n mysql delete pod mysql-0
kubectl -n mysql wait --for=condition=Ready pod/mysql-0 --timeout=300s
kubectl -n todoapp rollout status deployment/todoapp --timeout=120s
curl --fail --retry 12 --retry-all-errors --retry-delay 5 \
  http://localhost:30007/api/todolists/
```

Expect the list to remain after `mysql-0` is recreated with `data-mysql-0`.
The app can temporarily become unready while MySQL restarts. The data is local
to kind nodes: deleting the cluster destroys it.

## Run the existing test suite

Run tests in the built image using SQLite, without modifying the running DB:

```bash
docker run --rm -e SECRET_KEY=local-test-secret todoapp:statefulset \
  python manage.py test
```

To exercise the probe tests against MySQL, use a separate temporary `test_tododb`
database. Grant the exercise user access to it before running Django's tests:

```bash
kubectl -n mysql exec -i mysql-0 -- sh -c \
  'MYSQL_PWD="$MYSQL_ROOT_PASSWORD" exec mysql -u root' <<'SQL'
GRANT ALL PRIVILEGES ON test_tododb.* TO 'todoapp'@'%';
SQL
kubectl -n todoapp exec deployment/todoapp -- python manage.py test api.tests.HealthTests --noinput
```

For troubleshooting, use `kubectl -n mysql describe pod mysql-0`,
`kubectl -n mysql logs mysql-0`, and `kubectl -n todoapp logs deployment/todoapp`.
The old SQLite PV/PVC, ConfigMap, and HPA manifests are not used by bootstrap.
The Django development server is used for this local exercise.

## Cleanup

```bash
kind delete cluster --name "$CLUSTER_NAME"
```

This removes the exercise cluster and all its database data.
