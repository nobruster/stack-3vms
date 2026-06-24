"""Job de exemplo. Lê do MinIO com a credencial scoped do pipeline,
processa e grava tabela Iceberg/Parquet de volta no MinIO."""
import sys
from pyspark.sql import SparkSession

dt = sys.argv[1] if len(sys.argv) > 1 else "1970-01-01"

spark = SparkSession.builder.appName(f"etl_vendas_{dt}").getOrCreate()

df = (
    spark.read.parquet("s3a://lakehouse/vendas/raw/")
    .where(f"data = '{dt}'")
)
(
    df.groupBy("loja", "produto")
    .sum("valor")
    .write.mode("overwrite")
    .parquet(f"s3a://lakehouse/vendas/agg/dt={dt}/")
)
spark.stop()
