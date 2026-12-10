#!/bin/sh
# Genera config.json de Element a partir de config.template.json.
# Uso: sh write-config.sh <plantilla> <salida> <url-del-homeserver> <server_name>
set -eu

TEMPLATE="${1:?falta la plantilla}"
OUTPUT="${2:?falta el archivo de salida}"
HOMESERVER_URL="${3:?falta la URL del homeserver}"
SERVER_NAME="${4:?falta el server_name}"

sed -e "s|__HOMESERVER_URL__|${HOMESERVER_URL}|g" \
    -e "s|__SERVER_NAME__|${SERVER_NAME}|g" \
    "$TEMPLATE" > "$OUTPUT"

echo "config.json generado para ${HOMESERVER_URL}"
