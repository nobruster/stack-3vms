# Base Spark (master+worker). Bitnami saiu do Docker Hub em 2025 -> apache/spark.
# Adiciona os jars S3A (não vêm na imagem) p/ executors lerem/gravarem no MinIO.
# Mantenha a MESMA versão de Spark em master/worker/edge/jupyter.
FROM apache/spark:3.5.3

# ADD com URL evita depender de curl na imagem
ADD https://repo1.maven.org/maven2/org/apache/hadoop/hadoop-aws/3.3.4/hadoop-aws-3.3.4.jar /opt/spark/jars/
ADD https://repo1.maven.org/maven2/com/amazonaws/aws-java-sdk-bundle/1.12.262/aws-java-sdk-bundle-1.12.262.jar /opt/spark/jars/
