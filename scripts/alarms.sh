#!/bin/bash
# Creates the SNS topic and the CloudWatch alarms for variant 9656, and installs push-metrics.sh.
# Run on the k3s server from the folder holding both scripts:
#   sudo bash alarms.sh your-email@example.com
# Then confirm the subscription in the email AWS sends.
set -euo pipefail
export PATH=$PATH:/snap/bin AWS_DEFAULT_REGION=us-east-1
P=ci-alinur-turlybai-9656
NS=DebateApp
EMAIL=${1:?usage: sudo bash alarms.sh your-email@example.com}
cd "$(dirname "$0")"

echo "== 1. SNS topic and email subscription"
TOPIC=$(aws sns create-topic --name "$P-alerts" --query TopicArn --output text)
aws sns subscribe --topic-arn "$TOPIC" --protocol email --notification-endpoint "$EMAIL" --query SubscriptionArn --output text
echo "topic: $TOPIC (confirm the email from AWS Notifications)"

echo "== 2. Custom metrics every minute"
install -m 0755 push-metrics.sh /usr/local/bin/push-metrics.sh
echo '* * * * * root /usr/local/bin/push-metrics.sh >> /var/log/push-metrics.log 2>&1' > /etc/cron.d/push-metrics
/usr/local/bin/push-metrics.sh

alarm() { aws cloudwatch put-metric-alarm --alarm-actions "$TOPIC" --ok-actions "$TOPIC" --treat-missing-data notBreaching "$@"; }

echo "== 3. CPU above 80% on each k3s node (variant alert_cpu_pct)"
for id in $(aws ec2 describe-instances \
    --filters "Name=tag:Name,Values=$P-k3s-*" "Name=instance-state-name,Values=running" \
    --query 'Reservations[].Instances[].InstanceId' --output text); do
  name=$(aws ec2 describe-instances --instance-ids "$id" \
    --query 'Reservations[0].Instances[0].Tags[?Key==`Name`]|[0].Value' --output text)
  alarm --alarm-name "$name-cpu-above-80" --namespace AWS/EC2 --metric-name CPUUtilization \
    --dimensions "Name=InstanceId,Value=$id" --statistic Average --period 300 --evaluation-periods 1 \
    --threshold 80 --comparison-operator GreaterThanThreshold
done

echo "== 4. 5xx above 10 per minute (variant alert_5xx_per_min)"
alarm --alarm-name "$P-5xx-above-10-per-min" --namespace "$NS" --metric-name Http5xx \
  --statistic Sum --period 60 --evaluation-periods 1 --threshold 10 --comparison-operator GreaterThanThreshold

echo "== 5. Unhealthy targets: app pods not ready for 2 minutes"
alarm --alarm-name "$P-unhealthy-pods" --namespace "$NS" --metric-name UnhealthyPods \
  --statistic Maximum --period 60 --evaluation-periods 2 --threshold 1 --comparison-operator GreaterThanOrEqualToThreshold

echo "== 6. Disk usage above 80% on the k3s server"
alarm --alarm-name "$P-k3s-server-disk-above-80" --namespace "$NS" --metric-name DiskUsedPercent \
  --statistic Maximum --period 300 --evaluation-periods 1 --threshold 80 --comparison-operator GreaterThanThreshold

aws cloudwatch describe-alarms --alarm-name-prefix "$P" --query 'MetricAlarms[].[AlarmName,StateValue]' --output table
