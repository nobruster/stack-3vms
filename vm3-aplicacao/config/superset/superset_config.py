import os

# Metadados do Superset no Postgres da VM1 (via PgBouncer)
SQLALCHEMY_DATABASE_URI = (
    f"postgresql+psycopg2://superset:{os.environ['SUPERSET_DB_PASSWORD']}"
    f"@{os.environ['PGBOUNCER_HOST']}:{os.environ['PGBOUNCER_PORT']}/superset"
)

SECRET_KEY = os.environ["SUPERSET_SECRET_KEY"]

# Cache em Redis local (rate-limit + resultados); leve, não estoura a VM3
CACHE_CONFIG = {
    "CACHE_TYPE": "RedisCache",
    "CACHE_DEFAULT_TIMEOUT": 300,
    "CACHE_REDIS_URL": "redis://redis:6379/0",
}
RATELIMIT_STORAGE_URI = "redis://redis:6379/1"

# Conexão padrão sugerida ao Trino (mesma VM, localhost):
#   trino://metabase@trino:8080/hive
