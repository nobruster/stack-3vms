# Lakehouse Dataprev — 3 VMs (Docker)

Stack de data lakehouse distribuída em 3 máquinas virtuais, toda via Docker Compose.

## Distribuição

| | VM1 — Dados | VM2 — Processamento | VM3 — Aplicação |
|---|---|---|---|
| **Specs** | 12c · 128GB · 25TB | 12c · 128GB · 20TB | 8c · 256GB · 5TB |
| **Serviços** | MinIO, Hive Metastore, Postgres, PgBouncer, Airflow | Spark (master+worker), Jupyter (driver PySpark) | Trino, Metabase, Superset |
| **Papel** | Armazenamento + catálogo + orquestração | Processamento distribuído | Consulta SQL + BI |

```
VM1 — Dados                         VM2 — Processamento        VM3 — Aplicação
┌────────────────────────┐          ┌──────────────────┐       ┌────────────────────┐
│ MinIO (s3a, 25TB)      │◄────────►│ Spark master     │       │ Trino (180G heap)  │
│ Hive Metastore (9083)  │◄────────►│ Spark worker     │◄─────►│  ├ Metabase        │
│ Postgres + PgBouncer   │          │ Jupyter (driver) │       │  └ Superset        │
│ Airflow ──dispara job──┼─────────►│                  │       │                    │
└────────────────────────┘          └──────────────────┘       └────────────────────┘
        ▲                                                              │
        └──────────────── Trino lê do MinIO + resolve no Hive ◄────────┘
```

**Links pesados de rede** (exigem **10Gbps** entre VMs): Spark↔MinIO e Trino↔MinIO.

## Por que cada ferramenta está onde está

- **MinIO + Hive Metastore + Postgres** juntos na VM1: o catálogo aponta para o storage; ambos usam o Postgres local como backend. Disco de 25TB é exclusivo do MinIO.
- **Airflow** na VM1: sua interação mais pesada é com o próprio metadado (Postgres) — fica localhost. Só dispara jobs remotos no Spark, não processa.
- **Spark** sozinho na VM2: processamento intensivo precisa da máquina inteira; 20TB de spill.
- **Jupyter** na VM2: em client mode o driver PySpark roda no kernel → colado ao cluster evita tráfego driver↔executor cruzando VMs.
- **Trino** na VM3: regra de heap 70–85% só fecha nos 256GB. Serve os BI na mesma VM.
- **Metabase + Superset** na VM3: consomem SQL do Trino (localhost).

## Airflow → Spark (submissão)

O Airflow **não** roda driver Spark. Ele loga via **SSH** no nó `spark-edge` (VM2) e
dispara `spark-submit` em client mode — o **driver fica na VM2**, junto do cluster.

```
Airflow (VM1) ──SSH──► spark-edge (VM2) ──spark-submit──► spark-master ──► worker
   orquestra            driver do batch      client mode      executors (8 cores)
```

- **Identidade SSH**: usuário `spark` no spark-edge, autenticado por chave (gerada em `config/ssh/`).
- **Credencial de dados**: cada pipeline usa uma **service account scoped do MinIO**
  (ex.: `etl-vendas`, só o prefixo `vendas/`), passada via `--conf` no submit —
  propaga driver→executors. A root key nunca toca o job.
- **Por que não SparkSubmitOperator/client mode direto**: o driver cairia na VM1,
  exigindo Spark+Java na imagem do Airflow e quebrando a separação de camadas.

## Problemas tratados (mapa)

| # | Problema | Onde | Solução implementada |
|---|---|---|---|
| 🔴1 | Postgres = SPOF / esgota conexões | VM1 | Bancos isolados por serviço + **PgBouncer** (transaction pooling) + `max_connections=200` + backup → MinIO |
| 🔴2 | MinIO devora RAM e OOM mata o Postgres | VM1 | `mem_limit` em **todos** os containers; MinIO capado em 40g, Postgres reservado em 24g |
| 🔴3 | CPU da VM3 satura e derruba dashboards | VM3 | Trino **resource groups** (BI com fatia garantida) + `query.max-concurrent-queries=8` + `cpus` por container |
| 🟠4 | Rede é o gargalo (storage desacoplado) | todas | Parquet+Snappy padrão, pushdown, cache de metastore; requisito 10Gbps |
| 🟠5 | Spark enche disco de spill e falha | VM2 | `spark.local.dir` no volume de 20TB + `worker.cleanup.enabled` + `memory.fraction` |
| 🔴1-VM2 | `.collect()`/`.toPandas()` OOM no cluster | VM2 | `spark.driver.maxResultSize=4g` + `driver.memory` capado + `mem_limit` do Jupyter |
| 🔴2-VM2 | Driver vs executors disputando cores | VM2 | `SPARK_WORKER_CORES=9` reserva 3 p/ driver+kernel+OS |
| 🟠3-VM2 | Vários usuários, 1 cluster | VM2 | `spark.cores.max=3` por sessão → até 3 notebooks em paralelo |
| 🟠6 | Restart = perda de dados / crash-loop | todas | Volumes nomeados + `depends_on: service_healthy` + `restart: unless-stopped` |
| 🟡7 | UIs expostas sem auth | todas | Tokens/senhas obrigatórios; **TODO**: Traefik+Keycloak na borda da VM3 |
| 🔴8 | Driver Spark cairia na VM1 / submit sem identidade | VM1→VM2 | Nó `spark-edge` na VM2 + **SSHOperator** (driver na VM2); usuário `spark` por chave SSH |
| 🟠9 | Jobs rodando com a root key do MinIO | VM1→VM2 | **Service account scoped por pipeline** (`etl-vendas`), via `--conf` propagado aos executors |

## Validação contra documentação (rodada 2)

Correções aplicadas após checar as docs oficiais:

| Achado | Fonte | Correção |
|---|---|---|
| Imagens **Bitnami saíram do Docker Hub** (28/08/2025) | bitnami/containers#83267 | Spark migrado p/ `apache/spark:3.5.3` (master/worker/edge via `spark-class`) |
| Trino **removeu `hive.s3.*`** (legacy) na v470 | Trino S3 filesystem docs | `fs.s3.enabled=true` + `s3.*` nativo; imagem `trinodb/trino:476` |
| `query.max-concurrent-queries` **legado** | Trino resource groups docs | removido; concorrência via `hardConcurrencyLimit` |
| `providers-ssh` **já vem** na imagem Airflow | apache/airflow#34674 | removido o `_PIP_ADDITIONAL_REQUIREMENTS` |
| `hadoop-aws` tem que **casar com o Hadoop do host** | Hadoop S3A | Hive 4.0.0→**3.3.6**; Spark 3.5→**3.3.4** (versões distintas, de propósito) |
| Sessão SSH não-interativa **sem JAVA_HOME/PATH** | sshd | `.ssh/environment` + `PermitUserEnvironment yes` no spark-edge |

**Versões fixadas:** Spark 3.5.3 (idêntico em master/worker/edge/jupyter), Trino 476,
Hive 4.0.0, Airflow 2.10.3, Postgres 16.

## Subir

Em cada VM, na pasta correspondente:

```bash
cp .env.example .env      # editar TODOS os segredos
docker compose up -d
docker compose ps
```

Ordem: **VM1 → VM2 → VM3** (VM2/VM3 dependem do MinIO e do Hive Metastore da VM1).

## Pendências antes de produção

1. Confirmar **rede 10Gbps** entre as 3 VMs com a Dataprev.
2. Preencher `userlist.txt` do PgBouncer com os hashes SCRAM reais.
3. Agendar `scripts/backup.sh` no cron do host da VM1.
4. **Traefik + Keycloak** na VM3 para HTTPS único + SSO (hoje as UIs sobem em portas cruas).
5. Pinar versões `:latest` (Metabase/Superset/MinIO) em tags fixas.
6. Gerar o par de chaves SSH Airflow↔spark-edge (ver `vm2-processamento/config/ssh/README.md`)
   e criar as Airflow Variables `vendas_s3_key` / `vendas_s3_secret`.
7. Hardening: mover os segredos s3a de `--conf` (visíveis em `ps`) para o
   **Hadoop Credential Provider (jceks)** quando estabilizar.
8. **CVEs nas imagens base** (apache/hive, apache/superset, etc.): escanear com
   `trivy`/`grype` e fixar digests; trocar `:latest` (Metabase/Superset/MinIO) por tags.
