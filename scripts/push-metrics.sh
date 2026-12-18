#!/bin/bash
# Runs every minute on the k3s server (cron, installed by alarms.sh).
# Publishes custom CloudWatch metrics in namespace DebateApp:
#   Http5xx        5xx responses in the last minute, summed over all app pods (/metrics)
#   UnhealthyPods  desired replicas minus ready replicas (the cluster's "unhealthy targets")
#   DiskUsedPercent root disk of the k3s server
set -uo pipefail
export PATH=$PATH:/snap/bin AWS_DEFAULT_REGION=us-east-1
NS=DebateApp
K="k3s kubectl"
STATE=/var/lib/push-metrics
mkdir -p "$STATE"

total=0
for ip in $($K get pods -l app=debate-app -o jsonpath='{.items[*].status.podIP}'); do
  n=$(curl -s -m 3 "http://$ip:8000/metrics" \
      | awk '/^http_requests_total\{/ && /status="5[0-9][0-9]"/ {s+=$NF} END {printf "%d", s}')
  total=$((total + ${n:-0}))
done
last=$(cat "$STATE/last5xx" 2>/dev/null || echo "$total")
delta=$((total - last))
[ "$delta" -lt 0 ] && delta=$total   # a pod restarted and its counter reset
echo "$total" > "$STATE/last5xx"

desired=$($K get deploy debate-app -o jsonpath='{.spec.replicas}')
ready=$($K get deploy debate-app -o jsonpath='{.status.readyReplicas}')
unhealthy=$(( ${desired:-0} - ${ready:-0} ))
[ "$unhealthy" -lt 0 ] && unhealthy=0

disk=$(df --output=pcent / | tail -1 | tr -dc '0-9')

aws cloudwatch put-metric-data --namespace "$NS" --metric-data \
  "MetricName=Http5xx,Value=$delta,Unit=Count" \
  "MetricName=UnhealthyPods,Value=$unhealthy,Unit=Count" \
  "MetricName=DiskUsedPercent,Value=$disk,Unit=Percent"
echo "$(date -u +%T) 5xx=$delta unhealthy=$unhealthy disk=$disk%"
