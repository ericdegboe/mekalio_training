#!/bin/sh
set -eu
export PGOPTIONS='-c default_transaction_read_only=on'
for database in meka_admin_development meka_admin_test; do
  echo "$database"
  psql -q -h /tmp -XAt -v ON_ERROR_STOP=1 "$database" <<'SQL'
BEGIN READ ONLY;
select format('SELECT %L, count(*) FROM public.%I',tablename,tablename) from pg_tables where schemaname='public' order by tablename \gexec
COMMIT;
SQL
done
