#!/bin/sh
# Se ejecuta al iniciar el contenedor: genera /app/config.json con el dominio de Synapse del .env.
set -eu
sh /opt/kikitalk/write-config.sh \
  /opt/kikitalk/config.template.json \
  /app/config.json \
  "https://${MATRIX_DOMAIN}" \
  "${SYNAPSE_SERVER_NAME:-matrix.localhost}"
