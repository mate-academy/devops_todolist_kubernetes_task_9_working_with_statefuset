# MySQL StatefulSet for the ToDo app

## 1. Deploy
Docker, `kind` and `kubectl` must be installed.
Run from the root of the repository:

```bash
bash bootstrap.sh
```

## 2. Validate that the MySQL pods are running

The status of the MySQL pods should be `Running`:

```bash
kubectl get pods -n mysql
```

## 3. Validate that the PVCs are bound

The status of the PVCs should be `Bound`:
 
```bash
kubectl get pvc -n mysql
```

## 4. Validate that the headless Service exists

The list should contain `mysql`, and its `CLUSTER-IP` should be `None`:

```bash
kubectl get svc -n mysql
```

## 5. Validate that init.sql is mounted

Expected output: `init.sql`

```bash
kubectl exec mysql-0 -n mysql -- ls /docker-entrypoint-initdb.d
```

## 6. Validate that the app uses mysql-0

Expected output: `mysql-0.mysql.mysql.svc.cluster.local`

```bash
kubectl exec deployment/todoapp -n todoapp -- printenv HOST
```

The list of tables should contain `lists_todo` and `lists_todolist`:

```bash
kubectl exec mysql-0 -n mysql -- sh -c 'MYSQL_PWD="$MYSQL_PASSWORD" mysql -u "$MYSQL_USER" -e "SHOW TABLES;" app_db'
```