#!/usr/bin/env bash
set -euo pipefail

dump_path="${COGIS_DUMP_PATH:-/cogis/dump/cogis-stim-06-05}"
sample_rows="${COGIS_SAMPLE_ROWS:-100}"
db_user="${POSTGRES_USER:?POSTGRES_USER not set}"
db_name="${POSTGRES_DB:?POSTGRES_DB not set}"

echo "[cogis-init] dump_path=$dump_path sample_rows=$sample_rows user=$db_user db=$db_name"

if [[ ! -f "$dump_path" ]]; then
  echo "[cogis-init] dump file not found: $dump_path"
  exit 1
fi

psql -U "$db_user" -d "$db_name" -v ON_ERROR_STOP=1 <<SQL
CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE EXTENSION IF NOT EXISTS postgis;
CREATE EXTENSION IF NOT EXISTS pg_trgm;
CREATE SCHEMA IF NOT EXISTS stim AUTHORIZATION "$db_user";
SQL

echo "[cogis-init] import schema (all non-COPY statements)"
triggers_file="/tmp/cogis_triggers.sql"
rm -f "$triggers_file"

gzip -cd "$dump_path" | awk -v tf="$triggers_file" '
BEGIN{in_copy=0; out=0; trig=0}
in_copy==1 {
  if ($0=="\\.") in_copy=0
  next
}
{
  if ($0 ~ /^COPY / && $0 ~ /FROM stdin;$/) { in_copy=1; next }
  if ($0 ~ /^CREATE TRIGGER /) {
    print >> tf
    trig++
    next
  }
  print
  out++
  if (out % 20000 == 0) {
    print "[cogis-init] schema_lines", out, "triggers_saved", trig > "/dev/stderr"
    fflush("/dev/stderr")
  }
}
' | psql -U "$db_user" -d "$db_name" -v ON_ERROR_STOP=1

if [[ -f "$triggers_file" ]]; then
  echo "[cogis-init] import triggers (delayed)"
  psql -U "$db_user" -d "$db_name" -v ON_ERROR_STOP=0 -f "$triggers_file" || true
  echo "[cogis-init] trigger import finished (errors above are non-fatal)"
fi

if [[ "$sample_rows" == "0" ]]; then
  echo "[cogis-init] sample_rows=0, skipping data import"
  exit 0
fi

echo "[cogis-init] import data (COPY blocks only)"
gzip -cd "$dump_path" | awk -v n="$sample_rows" '
BEGIN{in_copy=0; kept=0; total=0; cur=""}
in_copy==0 {
  if ($0 ~ /^COPY / && $0 ~ /FROM stdin;$/) {
    in_copy=1
    kept=0
    cur=$0
    print
    print "[cogis-init] data_copy_begin", cur > "/dev/stderr"
    fflush("/dev/stderr")
  }
  next
}
in_copy==1 {
  if ($0=="\\.") {
    print "\\."
    print "[cogis-init] data_copy_end", cur, "rows_written", kept > "/dev/stderr"
    fflush("/dev/stderr")
    in_copy=0
    next
  }
  if (n < 0) { print; next }
  if (kept < n) {
    print
    kept++
    total++
    next
  }
  next
}
' | psql -U "$db_user" -d "$db_name" -v ON_ERROR_STOP=1

echo "[cogis-init] done"

