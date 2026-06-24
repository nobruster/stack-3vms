-- Bancos isolados por serviço: corrupção/lock em um não derruba os outros.
-- Resolve parte do "Postgres = SPOF": pelo menos isola os domínios.

CREATE USER hive     WITH PASSWORD :'hive_pw';
CREATE USER airflow  WITH PASSWORD :'airflow_pw';
CREATE USER metabase WITH PASSWORD :'metabase_pw';
CREATE USER superset WITH PASSWORD :'superset_pw';

CREATE DATABASE hive     OWNER hive;
CREATE DATABASE airflow  OWNER airflow;
CREATE DATABASE metabase OWNER metabase;
CREATE DATABASE superset OWNER superset;

GRANT ALL PRIVILEGES ON DATABASE hive     TO hive;
GRANT ALL PRIVILEGES ON DATABASE airflow  TO airflow;
GRANT ALL PRIVILEGES ON DATABASE metabase TO metabase;
GRANT ALL PRIVILEGES ON DATABASE superset TO superset;
