# Chave SSH Airflow -> spark-edge

Gere o par (no host, uma vez):

```bash
ssh-keygen -t ed25519 -N "" -f airflow_spark -C airflow@vm1
```

- **`airflow_spark.pub`** → copie para `vm2-processamento/config/ssh/airflow.pub`
  (montada como `authorized_keys` do usuário `spark` no spark-edge)
- **`airflow_spark`** (privada) → copie para `vm1-dados/config/ssh/airflow_spark`
  (montada no container do Airflow; referenciada pela conexão `spark_edge`)

Nunca commitar as chaves.
