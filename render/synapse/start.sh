#!/bin/sh
# Arranque de Synapse en Render: genera la configuración, inicia el servidor
# y, si se definió ADMIN_PASSWORD, crea la cuenta de administrador la primera vez.
set -eu

DATA="${SYNAPSE_DATA_DIR:-/data}"
python /render/gen_config.py

python -m synapse.app.homeserver -c "$DATA/homeserver.yaml" &
SYNAPSE_PID=$!

# Si Render detiene el contenedor, se lo pasamos a Synapse.
trap 'kill -TERM $SYNAPSE_PID 2>/dev/null' TERM INT

if [ -n "${ADMIN_PASSWORD:-}" ]; then
  echo "Esperando a que Synapse responda para crear el administrador..."
  i=0
  until python -c "import urllib.request,sys; urllib.request.urlopen('http://127.0.0.1:${PORT:-8008}/health', timeout=2)" 2>/dev/null; do
    i=$((i + 1))
    if [ "$i" -gt 90 ] || ! kill -0 "$SYNAPSE_PID" 2>/dev/null; then
      echo "Synapse no respondió; no se creó el administrador."
      break
    fi
    sleep 2
  done
  # Si la cuenta ya existe, register_new_matrix_user falla y no pasa nada.
  register_new_matrix_user -c "$DATA/homeserver.yaml" \
    -u "${ADMIN_USERNAME:-admin}" -p "$ADMIN_PASSWORD" -a \
    "http://127.0.0.1:${PORT:-8008}" >/dev/null 2>&1 \
    && echo "Administrador '${ADMIN_USERNAME:-admin}' creado." \
    || echo "El administrador '${ADMIN_USERNAME:-admin}' ya existía (o no se pudo crear)."
fi

wait "$SYNAPSE_PID"
