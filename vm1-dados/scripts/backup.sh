#!/bin/bash
# Backup do Postgres -> MinIO. Resolve parte do "Postgres = SPOF".
# Agendar via cron no host: 0 2 * * * /caminho/scripts/backup.sh
set -euo pipefail

STAMP=$(date +%Y%m%d_%H%M%S)
TMP=/tmp/pg_backup_${STAMP}.sql.gz

# dump de todos os bancos de metadados
docker exec vm1-postgres pg_dumpall -U "${POSTGRES_USER:-postgres}" | gzip > "${TMP}"

# envia para bucket de backup no MinIO (mc já configurado no container minio-mc)
docker exec vm1-minio-mc mc cp "${TMP}" "local/backups/postgres/pg_${STAMP}.sql.gz" \
  || { echo "Falha no upload do backup"; exit 1; }

# retenção: mantém 14 dias localmente
find /tmp -name 'pg_backup_*.sql.gz' -mtime +14 -delete
echo "Backup ${STAMP} concluído."
