# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repo is

Not application code — it's the **deployment** of an open-source data lakehouse for
Dataprev, split across **3 separate VMs**, each with its own Docker Compose stack.
There is no build/test/lint; the unit of work is a `docker compose` stack per VM.

| Dir | VM | Specs | Role | Services |
|---|---|---|---|---|
| `vm1-dados/` | VM1 — Dados | 12c·128GB·25TB | Storage + catálogo + orquestração | MinIO, Hive Metastore, Postgres, PgBouncer, Airflow |
| `vm2-processamento/` | VM2 — Processamento | 12c·128GB·20TB | Processamento distribuído | Spark (master+worker), Jupyter, spark-edge |
| `vm3-aplicacao/` | VM3 — Aplicação | 8c·256GB·5TB | Consulta SQL + BI | Trino, Metabase, Superset, Redis |

`README.md` has the full architecture, the problem→solution map, and the rationale for
every placement decision. Read it before changing topology.

## Deploy

Each VM is deployed independently, **in order VM1 → VM2 → VM3** (VM2/VM3 depend on
MinIO + Hive Metastore on VM1). On each VM:

```bash
cp .env.example .env          # fill ALL secrets first
docker compose up -d --build  # --build: custom images for Spark/Hive/spark-edge
docker compose ps
docker compose logs -f <service>
```

One-time before VM2/Airflow work:
- Generate the SSH keypair (`vm2-processamento/config/ssh/README.md`): public →
  `vm2-processamento/config/ssh/airflow.pub`, private → `vm1-dados/config/ssh/airflow_spark`.
- Create Airflow Variables `vendas_s3_key` / `vendas_s3_secret` (used by the DAG).

## Cross-file invariants (the easy way to break this)

These span multiple files and have no single source of truth — change them together:

- **VM IPs are hardcoded** as `10.0.0.1` (VM1) / `10.0.0.2` (VM2) / `10.0.0.3` (VM3) in:
  every `.env.example`, `vm2-processamento/config/spark/spark-defaults.conf`,
  `vm3-aplicacao/config/trino/catalog/hive.properties`, and the Airflow `AIRFLOW_CONN_SPARK_EDGE`.
  Replace all of them for a real deployment.
- **Spark version must be identical** across master, worker, spark-edge, and Jupyter
  (currently 3.5.3 / Jupyter tag `spark-3.5.3`). Standalone driver↔cluster needs a match.
- **`hadoop-aws` version must match the host's bundled Hadoop**, and the two hosts differ:
  Hive 4.0.0 → `hadoop-aws-3.3.6`; Spark 3.5 → `hadoop-aws-3.3.4`. Mismatched = S3A
  `NoSuchMethodError`. See the Dockerfiles in `vm1-dados/config/hive/` and `vm2-processamento/config/spark/`.
- **Postgres (VM1) is the shared backend** for Hive, Airflow, Metabase, Superset — all
  through PgBouncer (`pgbouncer:6432` / `10.0.0.1:6432`), never direct. It's a SPOF;
  isolated DBs + pooling + backup are the mitigations.
- **`mem_limit` on every container is load-bearing**, not cosmetic: VM1's caps stop MinIO's
  GET cache from OOM-killing Postgres; VM3's `cpus` + Trino resource groups stop a query
  from starving the dashboards. Don't remove them when adding services.

## Airflow → Spark submission

Airflow does **not** run Spark drivers. The DAG (`vm1-dados/dags/etl_vendas.py`) uses
`SSHOperator` → SSH into the `spark-edge` container (VM2:2222) → `spark-submit --deploy-mode
client`, so the **driver runs on VM2**, not VM1. Per-pipeline MinIO service accounts
(scoped, not the root key) are exported into the SSH session and passed via `--conf`
(propagates driver→executors). Never reintroduce `SparkSubmitOperator` client-mode from VM1
— it would drag the driver onto the data layer.

## Version-sensitive gotchas (validated against docs)

- Bitnami images left Docker Hub (Aug 2025) → Spark uses `apache/spark` (started via
  `spark-class`, not a `SPARK_MODE` entrypoint).
- Trino removed legacy `hive.s3.*` in v470 → uses native S3 (`fs.s3.enabled=true` + `s3.*`).
  The enable flag was renamed `fs.native-s3.enabled` → `fs.s3.enabled` around v475; if you
  pin a different Trino version, that one line in `hive.properties` is what changes.
- Trino concurrency is governed by resource groups (`hardConcurrencyLimit`), not the removed
  `query.max-concurrent-queries`.
- Hive Metastore is the most version-fragile service (schema init + S3A jars) — test it first.
