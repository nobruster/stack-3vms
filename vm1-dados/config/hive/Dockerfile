# Hive Metastore standalone com os jars S3A (não vêm na imagem base).
# Sem esses jars o metastore não fala com o MinIO.
# ADD com URL evita depender de curl na imagem.
# IMPORTANTE: hadoop-aws DEVE casar com o Hadoop do Hive 4.0.0 (3.3.6),
# diferente do Spark 3.5 (3.3.4). Versões trocadas = NoSuchMethodError no S3A.
FROM apache/hive:4.0.0

ADD https://repo1.maven.org/maven2/org/apache/hadoop/hadoop-aws/3.3.6/hadoop-aws-3.3.6.jar /opt/hive/lib/
ADD https://repo1.maven.org/maven2/com/amazonaws/aws-java-sdk-bundle/1.12.367/aws-java-sdk-bundle-1.12.367.jar /opt/hive/lib/
