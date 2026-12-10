#!/bin/sh
# Build del sitio estático del panel de administración en Render.
# Usa Ketesa: la versión mantenida de Synapse Admin (antes etkecc/synapse-admin).
# Descarga la versión fijada y la deja apuntando solo a tu servidor Synapse.
#
# Variables:
#   HOMESERVER_URL         URL pública de Synapse, ej. https://kikitalk-synapse.onrender.com
#   SYNAPSE_ADMIN_VERSION  versión de Ketesa (por defecto la misma que en Docker)
set -eu

SYNAPSE_ADMIN_VERSION="${SYNAPSE_ADMIN_VERSION:-v1.5.2}"
HOMESERVER_URL="${HOMESERVER_URL:-https://kikitalk-synapse.onrender.com}"
HOMESERVER_URL="${HOMESERVER_URL%/}"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/dist-admin"

echo "Descargando Ketesa (Synapse Admin) $SYNAPSE_ADMIN_VERSION..."
rm -rf "$OUT" && mkdir -p "$OUT"
curl -fsSL "https://github.com/etkecc/ketesa/releases/download/${SYNAPSE_ADMIN_VERSION}/ketesa.tar.gz" \
  | tar -xz -C "$OUT" --strip-components=1

# Solo permite conectarse a tu servidor (el campo "Homeserver URL" queda fijo).
printf '{\n  "restrictBaseUrl": "%s"\n}\n' "$HOMESERVER_URL" > "$OUT/config.json"

# Pestaña del navegador con el nombre del proyecto
sed -i 's|<title>[^<]*</title>|<title>KiKiTalk · Administración</title>|' "$OUT/index.html"
cp "$ROOT/element/branding/assets/icons/24.png" "$OUT/favicon.ico"

echo "Panel de administración listo para $HOMESERVER_URL"
