#!/bin/sh
# Mahalliy sinov: toza baza → Supabase nusxasi → migratsiyalar → sinovlar
set -e
service postgresql status >/dev/null 2>&1 || service postgresql start >/dev/null 2>&1
cd "$(dirname "$0")/.."
DB=da_test
su postgres -c "psql -q -c 'drop database if exists $DB' -c 'create database $DB'" >/dev/null 2>&1
su postgres -c "psql -q -v ON_ERROR_STOP=1 -d $DB -f tests/00_supabase_stub.sql" >/dev/null
for f in migrations/*.sql; do case "$f" in *cron*) continue;; esac; su postgres -c "psql -q -v ON_ERROR_STOP=1 -d $DB -f $f" >/dev/null; done
for f in tests/[0-9][0-9]_*; do
  [ "$f" = tests/00_supabase_stub.sql ] && continue
  echo "=== $f"
  case "$f" in
    *.py) python3 "$f" > /tmp/da_sinov.sql; chmod 644 /tmp/da_sinov.sql; F=/tmp/da_sinov.sql ;;
    *) F=$f ;;
  esac
  su postgres -c "psql -q -d $DB -f $F" 2>&1 | sed 's/^ *//' | grep -v '^$\|^-*$\|row)\|?column?\|_kun" already'
done
