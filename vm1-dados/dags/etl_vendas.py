"""Dispara o ETL de vendas no cluster Spark da VM2 via SSH.

Airflow (VM1) -> SSH no spark-edge (VM2) -> spark-submit (client mode).
O DRIVER roda na VM2; a VM1 só orquestra.

Credencial: a chave scoped do pipeline (etl-vendas) é exportada no ambiente
da sessão SSH e passada via --conf, propagando driver->executors. A root key
do MinIO nunca toca este job.
"""
from datetime import datetime, timedelta
from airflow import DAG
from airflow.providers.ssh.operators.ssh import SSHOperator

default_args = {
    "owner": "dados",
    "retries": 2,
    "retry_delay": timedelta(minutes=5),
}

# caminho absoluto: sessão SSH não-interativa não tem /opt/spark/bin no PATH
SPARK_SUBMIT = """
/opt/spark/bin/spark-submit \
  --master spark://spark-master:7077 \
  --deploy-mode client \
  --conf spark.cores.max=3 \
  --conf spark.hadoop.fs.s3a.access.key=$AWS_ACCESS_KEY_ID \
  --conf spark.hadoop.fs.s3a.secret.key=$AWS_SECRET_ACCESS_KEY \
  /opt/jobs/etl_vendas.py {{ ds }}
"""

with DAG(
    dag_id="etl_vendas",
    start_date=datetime(2026, 1, 1),
    schedule="0 2 * * *",          # 02:00 — janela batch, fora do uso interativo
    catchup=False,
    default_args=default_args,
    max_active_runs=1,             # 1 run por vez: não satura o cluster
    tags=["spark", "vendas"],
) as dag:

    run_etl = SSHOperator(
        task_id="spark_submit_etl_vendas",
        ssh_conn_id="spark_edge",
        # creds scoped exportadas na sessão SSH (não ficam no DAG nem em Variables)
        environment={
            "AWS_ACCESS_KEY_ID": "{{ var.value.vendas_s3_key }}",
            "AWS_SECRET_ACCESS_KEY": "{{ var.value.vendas_s3_secret }}",
        },
        command=SPARK_SUBMIT,
        cmd_timeout=3600,
        conn_timeout=30,
    )
