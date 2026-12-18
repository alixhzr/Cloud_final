#!/bin/bash
# Re-clone the PostgreSQL replica from the primary (after a promote drill left it standalone).
# Run on ci-alinur-turlybai-9656-pg-replica:  sudo bash rebuild-replica.sh
# WARNING: deletes this VM's PostgreSQL data directory; the primary is not touched.
set -euo pipefail
export PATH=$PATH:/snap/bin AWS_DEFAULT_REGION=us-east-1
PREFIX=ci-alinur-turlybai-9656
PRIMARY=10.221.20.10
DATA=/var/lib/postgresql/16/main

REPL_PW="$(aws ssm get-parameter --with-decryption --name "/$PREFIX/db/replication_password" --query Parameter.Value --output text)"
test -n "$REPL_PW" || { echo "ERROR: replication password is empty"; exit 1; }

echo "== 1. Check the primary answers"
sudo -u postgres env PGPASSWORD="$REPL_PW" psql "host=$PRIMARY user=replication dbname=postgres replication=database" -c "IDENTIFY_SYSTEM;" >/dev/null
echo "primary $PRIMARY reachable"

echo "== 2. Stop and wipe the local copy"
pg_ctlcluster 16 main stop || true
find "$DATA" -mindepth 1 -delete

echo "== 3. Clone from the primary as a streaming standby"
sudo -u postgres env PGPASSWORD="$REPL_PW" pg_basebackup -h "$PRIMARY" -U replication -D "$DATA" -R -X stream -P
test -f "$DATA/standby.signal"
pg_ctlcluster 16 main start
sleep 3

echo "== 4. Evidence"
sudo -u postgres psql -c "select pg_is_in_recovery();"
sudo -u postgres psql -c "select status, sender_host from pg_stat_wal_receiver;"
sudo -u postgres psql -d campus -c "select id, title from items order by id;"
