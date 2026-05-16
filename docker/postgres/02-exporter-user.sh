#!/usr/bin/env bash
# Crea el usuario para postgres_exporter usando las env vars del contenedor.
# Se ejecuta automáticamente por la imagen postgres en el primer arranque.

set -e

: "${POSTGRES_EXPORTER_USER:=exporter}"
: "${POSTGRES_EXPORTER_PASSWORD:=changeme}"

psql -v ON_ERROR_STOP=1 \
     --username "$POSTGRES_USER" \
     --dbname  "$POSTGRES_DB" <<-EOSQL
    DO \$\$
    BEGIN
        IF NOT EXISTS (
            SELECT 1 FROM pg_roles WHERE rolname = '${POSTGRES_EXPORTER_USER}'
        ) THEN
            CREATE USER ${POSTGRES_EXPORTER_USER}
                WITH PASSWORD '${POSTGRES_EXPORTER_PASSWORD}';
            GRANT pg_monitor TO ${POSTGRES_EXPORTER_USER};
        END IF;
    END
    \$\$;
EOSQL

echo "Usuario ${POSTGRES_EXPORTER_USER} listo para postgres_exporter."
