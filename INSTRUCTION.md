# How to validate

## 1. Deploy everything

```bash
./bootstrap.sh
```

## 2. Check MySQL

```bash
kubectl get statefulset,pods,svc,pvc -n mysql
```

Expected: 3 pods `mysql-0`, `mysql-1`, `mysql-2` in `Running` / `READY 1/1`, a headless service `mysql` (`CLUSTER-IP: None`) and 3 PVCs `data-mysql-*`.

Check that `init.sql` was applied:

```bash
kubectl exec -it mysql-0 -n mysql -- mysql -uroot -p1234 -e "SHOW DATABASES; SHOW TABLES FROM app_db;"
```

Expected: database `app_db` with table `counter`.

## 3. Check the app

```bash
kubectl get pods,svc -n todoapp
```

Open http://localhost:30007 — the ToDo app should load.
