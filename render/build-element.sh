#!/bin/sh
# Build del sitio estático de Element (KiKiTalk) en Render.
# Descarga la versión fijada de Element, le aplica la marca y genera config.json.
#
# Variables:
#   HOMESERVER_URL   URL pública de Synapse, ej. https://kikitalk-synapse.onrender.com
#   ELEMENT_VERSION  versión de Element a usar (por defecto la misma que en Docker)
set -eu

ELEMENT_VERSION="${ELEMENT_VERSION:-v1.12.36}"
HOMESERVER_URL="${HOMESERVER_URL:-https://kikitalk-synapse.onrender.com}"
HOMESERVER_URL="${HOMESERVER_URL%/}"
SERVER_NAME="$(echo "$HOMESERVER_URL" | sed -e 's|^https\?://||' -e 's|/.*$||')"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/dist"

echo "Descargando Element $ELEMENT_VERSION..."
rm -rf "$OUT" && mkdir -p "$OUT"
curl -fsSL "https://github.com/element-hq/element-web/releases/download/${ELEMENT_VERSION}/element-${ELEMENT_VERSION}.tar.gz" \
  | tar -xz -C "$OUT" --strip-components=1

sh "$ROOT/element/branding/apply.sh" "$OUT"
sh "$ROOT/element/branding/write-config.sh" "$ROOT/element/config.template.json" "$OUT/config.json" "$HOMESERVER_URL" "$SERVER_NAME"
