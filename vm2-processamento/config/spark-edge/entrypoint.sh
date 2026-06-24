#!/bin/bash
set -e

# chave pública do Airflow (montada read-only) -> authorized_keys do usuário spark
if [ -f /keys/airflow.pub ]; then
  cp /keys/airflow.pub /home/spark/.ssh/authorized_keys
  chmod 600 /home/spark/.ssh/authorized_keys
  chown spark:spark /home/spark/.ssh/authorized_keys
fi

# Sessões SSH não-interativas não herdam env do container nem sourceiam /etc/profile.
# Sem isto, spark-class não acha o Java. PermitUserEnvironment injeta estas vars.
cat > /home/spark/.ssh/environment <<'EOF'
JAVA_HOME=/opt/java/openjdk
SPARK_HOME=/opt/spark
PATH=/opt/java/openjdk/bin:/opt/spark/bin:/usr/local/bin:/usr/bin:/bin
EOF
chmod 600 /home/spark/.ssh/environment
chown spark:spark /home/spark/.ssh/environment

ssh-keygen -A
sed -i 's/^#\?PasswordAuthentication.*/PasswordAuthentication no/' /etc/ssh/sshd_config
sed -i 's/^#\?PermitRootLogin.*/PermitRootLogin no/' /etc/ssh/sshd_config
sed -i 's/^#\?PermitUserEnvironment.*/PermitUserEnvironment yes/' /etc/ssh/sshd_config

exec /usr/sbin/sshd -D -e
