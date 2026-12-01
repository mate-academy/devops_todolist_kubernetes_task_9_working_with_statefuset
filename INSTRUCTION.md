Deploy everything

If a kind cluster already exists, delete it first.

command:
kind delete cluster

From the project root run:

command:
chmod +x bootstrap.sh
./bootstrap.sh

The script creates the kind cluster, builds the app image, loads it into the cluster and applies all manifests. It takes a few minutes because MySQL pods start one by one.

Check the MySQL StatefulSet

command:
kubectl get pods -n mysql

Expected: mysql-0, mysql-1, mysql-2 are 1/1 Running.

command:
kubectl get pvc -n mysql
kubectl get svc -n mysql

Expected: three Bound PVCs (mysql-data-mysql-0, mysql-data-mysql-1, mysql-data-mysql-2) and the service mysql-headless with CLUSTER-IP None.

Check that init.sql was applied

command:
kubectl exec -n mysql mysql-0 -- sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" -e "SHOW TABLES FROM shop;"'

Expected: the test table from init.sql and the Django tables (auth_user and others).

Check the application

command:
kubectl get pods -n todoapp
kubectl logs deploy/todoapp -n todoapp

Expected: pods are 1/1 Running, logs show the applied migrations and the line Starting development server at http://0.0.0.0:8080/.

Right after the start /api/ready can return 500 for about 30 seconds, then it returns 200.

Open a second terminal and run:

command:
kubectl port-forward -n todoapp deploy/todoapp 8080:8080

In the first terminal run:

command:
curl -i http://localhost:8080/api/ready

Expected: HTTP 200. If you get 500, wait 30 seconds and try again.

Check the db connection settings

The app reads NAME, USER, PASSWORD and HOST from the db-secret Secret.

command:
kubectl describe secret db-secret -n todoapp

Expected: the keys NAME, USER, PASSWORD, HOST are listed (values are not shown).

command:
kubectl get secret db-secret -n todoapp -o jsonpath='{.data.HOST}' | base64 --decode

Expected: mysql-0.mysql-headless.mysql.svc.cluster.local