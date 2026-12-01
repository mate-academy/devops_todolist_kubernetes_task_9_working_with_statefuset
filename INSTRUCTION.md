Deploy everything
From the project root:

command:
chmod +x bootstrap.sh
./bootstrap.sh

The script creates the `kind` cluster, builds and loads the app image,
and applies all manifests.

Check the MySQL StatefulSet

command:
kubectl get pods -n mysql

Expected: `mysql-0`, `mysql-1`, `mysql-2` are `1/1 Running`.

command:
kubectl get pvc -n mysql
kubectl get svc -n mysql

Expected: three `Bound` PVCs and the headless service `mysql-headless` (`CLUSTER-IP` is `None`).

Check that init.sql was applied

command:
kubectl exec -n mysql mysql-0 -- sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" -e "SHOW TABLES FROM shop;"'


Expected: the `test` table from `init.sql` and the Django tables.

Check the application

command:
kubectl get pods -n todoapp
kubectl logs deploy/todoapp -n todoapp


Expected: pods are `1/1 Running`; the logs show the Django server started
without database connection errors.

command:
kubectl port-forward -n todoapp deploy/todoapp 8080:8080
curl http://localhost:8080/api/ready


Expected: HTTP 200.

Check the db connection settings

The app reads `NAME`, `USER`, `PASSWORD`, `HOST` from the `db-secret` Secret.
`HOST` points to `mysql-0.mysql-headless.mysql.svc.cluster.local`.

command:
kubectl get secret db-secret -n todoapp