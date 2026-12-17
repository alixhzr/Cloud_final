## Variant

| Field | Value | How it will be applied | Evidence |
|---|---|---|---|
| theme | Debate club motions | `APP_NAME`; items are motions | |
| resource_prefix | ci-alinur-turlybai-9656 | every resource name and `Project` tag | |
| vpc_cidr | 10.221.0.0/16 | public .0/.1, app .10/.11, db .20/.21 (/24, two zones) | |
| traffic_pattern | spiky | HPA; node capacity plan; spike load test | |
| rpo | 15 min | streaming replica; `pg_dump` to bucket at least every 15 min | |
| rto | 30 min | timed restore and failover drills | |
| monthly_budget_usd | 40 | budget alert (Learner Lab: spend counter) | |
| db_engine | postgresql | primary + replica on VMs in two zones | |
| clickhouse_required | yes | self-hosted node, `CLICKHOUSE_URL` | |
| cluster | k3s-fixed-3-nodes | 3 k3s VMs over two zones, Terraform templates | |
| hpa_cpu_target | 60 | HPA, min 2 replicas | |
| password_min_length | 12 | database, app checker, CI test | |
| password_require_symbol | no | database, app checker, CI test | |
| alert_cpu_pct | 80 | CPU alarm | |
| alert_5xx_per_min | 10 | 5xx alarm | |
| backup_retention_days | 7 | snapshot policy and bucket lifecycle | |
