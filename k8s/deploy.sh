#!/bin/bash
# Deploy the app on the k3s server. Run in Session Manager on ci-alinur-turlybai-9656-k3s-server:
#   sudo bash deploy.sh ghcr.io/alixhzr/cloud_final:<git-sha>
# Reads secrets from SSM Parameter Store with the instance role; prints no secret values.
set -euo pipefail
PREFIX=ci-alinur-turlybai-9656
REPO_RAW=https://raw.githubusercontent.com/alixhzr/Cloud_final/main
export AWS_DEFAULT_REGION=us-east-1
export PATH=$PATH:/snap/bin
IMAGE=${1:?usage: sudo bash deploy.sh ghcr.io/alixhzr/cloud_final:<git-sha>}
K="k3s kubectl"

get() { aws ssm get-parameter --with-decryption --name "/$PREFIX/$1" --query Parameter.Value --output text; }

echo "== 1. IMDSv2 hop limit 2 on k3s nodes (pods reach the instance role for S3)"
for id in $(aws ec2 describe-instances \
    --filters "Name=tag:Name,Values=$PREFIX-k3s-*" "Name=instance-state-name,Values=running" \
    --query 'Reservations[].Instances[].InstanceId' --output text); do
  aws ec2 modify-instance-metadata-options --instance-id "$id" \
    --http-tokens required --http-put-response-hop-limit 2 --http-endpoint enabled \
    --query 'InstanceMetadataOptions.HttpPutResponseHopLimit' --output text | sed "s/^/$id hop limit: /"
done

echo "== 2. Secret app-secrets from SSM (values are not printed)"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT; chmod 700 "$TMP"
# printf "$(get)" instead of "get > file": the snap aws-cli wrote empty files that way
printf '%s' "$(get app/secret_key)" > "$TMP/SECRET_KEY"
printf '%s' "$(get db/app_rw_password)" > "$TMP/DB_PASSWORD"
printf 'clickhouse://analytics:%s@10.221.20.20:8123/campus' "$(get db/clickhouse_password)" > "$TMP/CLICKHOUSE_URL"
for k in SECRET_KEY DB_PASSWORD CLICKHOUSE_URL; do
  test -s "$TMP/$k" || { echo "ERROR: $k is empty"; exit 1; }
done
$K create secret generic app-secrets \
  --from-file=SECRET_KEY="$TMP/SECRET_KEY" \
  --from-file=DB_PASSWORD="$TMP/DB_PASSWORD" \
  --from-file=CLICKHOUSE_URL="$TMP/CLICKHOUSE_URL" \
  --dry-run=client -o yaml | $K apply -f -

echo "== 3. Remove the nginx demo (it holds NodePort 30080)"
$K delete deployment/debate-demo service/debate-demo --ignore-not-found

echo "== 4. Apply manifests with image $IMAGE"
curl -fsSL "$REPO_RAW/k8s/app.yaml" \
  | sed -e "s#IMAGE_PLACEHOLDER#$IMAGE#" -e "s#GIT_SHA_PLACEHOLDER#\"${IMAGE##*:}\"#" \
  | $K apply -f -
$K rollout status deployment/debate-app --timeout=300s

echo "== 5. Evidence"
$K get nodes -L topology.kubernetes.io/zone
$K get pods -o wide -l app=debate-app
$K get svc,ingress,hpa,pdb
$K rollout history deployment/debate-app
curl -s http://localhost:30080/readyz; echo
