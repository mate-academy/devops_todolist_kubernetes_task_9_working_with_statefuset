# Validate the MySQL StatefulSet

Use Docker with Linux containers, kind, kubectl, Bash and OpenSSL. Run the commands from the repository root in one Bash session. For a fresh deployment, the cluster name `mate-todo-statefulset` must be available. If bootstrap has already completed, start with the pod checks below.

Bootstrap creates the cluster with a separate kubeconfig, builds the Django image and waits for MySQL to become ready before deploying the application. The three MySQL instances are independent. Each has its own database and persistent volume. Django uses only `mysql-0`. Database replication is outside the scope of this task.

```bash
bash bootstrap.sh
```

## Check the pods, volumes and initialization

```bash
cluster=mate-todo-statefulset
config=$(mktemp)
trap 'rm -f "$config"' EXIT
kind get kubeconfig --name "$cluster" > "$config"
k=(kubectl --kubeconfig "$config" --context "kind-$cluster")
app=("${k[@]}" -n todoapp exec deployment/todoapp -c todoapp --)
"${k[@]}" -n mysql get pods,pvc
"${k[@]}" -n mysql logs mysql-1 | grep '/docker-entrypoint-initdb.d/init.sql'
```

Expect three pods (`mysql-0` through `mysql-2`) showing `1/1 Running` and three claims (`data-mysql-0` through `data-mysql-2`) showing `Bound`. The log should show that MySQL ran `init.sql` on first startup. The script creates `tododb` and grants `todoapp` access to it.

## Verify the Django connection

```bash
"${app[@]}" python manage.py shell -c 'import os, socket; from django.db import connection; h = os.environ["HOST"]; print(h, socket.gethostbyname(h)); c = connection.cursor(); c.execute("SELECT DATABASE(), CURRENT_USER(), @@hostname"); print(connection.vendor, c.fetchone())'
"${app[@]}" python manage.py migrate --check
"${app[@]}" python -c 'from urllib.request import urlopen; r = urlopen("http://todoapp-service/api/health"); print(r.status, r.read().decode())'
```

The first command prints `mysql-0.mysql.mysql.svc.cluster.local`, its IP address and `mysql ('tododb', 'todoapp@%', 'mysql-0')`. The migration check exits with status 0. The HTTP request through the application Service returns `200 Health OK`.

## Verify persistence

Create a list through Django, save its primary key and recreate the database pod. Then read the same list through Django.

```bash
id=$("${app[@]}" python manage.py shell -c 'from lists.models import TodoList; print(TodoList.objects.create(title="PVC check").pk)')
uid=$("${k[@]}" -n mysql get pod mysql-0 -o jsonpath='{.metadata.uid}')
"${k[@]}" -n mysql delete pod mysql-0
"${k[@]}" -n mysql wait --for=create pod/mysql-0 --timeout=2m
"${k[@]}" -n mysql wait --for=condition=Ready pod/mysql-0 --timeout=10m
test "$uid" != "$("${k[@]}" -n mysql get pod mysql-0 -o jsonpath='{.metadata.uid}')"
"${app[@]}" python manage.py shell -c "from lists.models import TodoList; row = TodoList.objects.get(pk=$id); print(row.pk, row.title); assert row.title == 'PVC check'; row.delete()"
```

The replacement pod has a new UID. Django prints the original list ID and `PVC check`, then deletes the test record.
