#!/bin/bash
# Roda no primeiro boot do Postgres. Injeta as senhas dos serviços via psql vars.
set -e
psql -v ON_ERROR_STOP=1 \
  -v hive_pw="$HIVE_DB_PASSWORD" \
  -v airflow_pw="$AIRFLOW_DB_PASSWORD" \
  -v metabase_pw="$METABASE_DB_PASSWORD" \
  -v superset_pw="$SUPERSET_DB_PASSWORD" \
  --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" \
  -f /docker-entrypoint-initdb.d/init-databases.sql
