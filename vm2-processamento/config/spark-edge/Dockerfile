# Nó de submissão (edge): Airflow loga via SSH e roda spark-submit aqui.
# Driver roda NESTE container (client mode) -> fica na VM2, não na VM1.
FROM apache/spark:3.5.3

# jars S3A (mesma versão do cluster)
ADD https://repo1.maven.org/maven2/org/apache/hadoop/hadoop-aws/3.3.4/hadoop-aws-3.3.4.jar /opt/spark/jars/
ADD https://repo1.maven.org/maven2/com/amazonaws/aws-java-sdk-bundle/1.12.262/aws-java-sdk-bundle-1.12.262.jar /opt/spark/jars/

USER root
# sshd + ajusta o usuário 'spark' que JÁ existe na imagem (não recriar)
RUN apt-get update && \
    apt-get install -y --no-install-recommends openssh-server && \
    rm -rf /var/lib/apt/lists/* && \
    mkdir -p /var/run/sshd /home/spark/.ssh && \
    usermod -d /home/spark -s /bin/bash spark && \
    chown -R spark:spark /home/spark && chmod 700 /home/spark/.ssh

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

EXPOSE 22
ENTRYPOINT ["/entrypoint.sh"]
