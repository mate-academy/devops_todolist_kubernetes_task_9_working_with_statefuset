# Validation Instructions
Deploy all resources:
`bash .infrastructure/bootstrap.sh`

Verify the MySQL StatefulSet three replicas Secret references probes resource limits and requests and init.sql mount:
`kubectl describe statefulset mysql -n mysql`

Verify persistent storage:
`kubectl get pvc -n mysql`

Verify Headless Service:
`kubectl get svc mysql -n mysql`

Verify Deployment and database Secret references:
`kubectl describe deployment todoapp -n todoapp`

`kubectl exec -n todoapp deployment/todoapp -- printenv HOST`