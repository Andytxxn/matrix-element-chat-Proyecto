#!/bin/sh
# Aplica la marca KiKiTalk a una copia de Element Web.
# Uso: sh apply.sh <carpeta-de-element>
# Se usa en dos sitios: al construir la imagen Docker (local) y en el build de Render.
set -eu

WEBROOT="${1:?Uso: apply.sh <carpeta-de-element>}"
HERE="$(cd "$(dirname "$0")" && pwd)"

# 1. Copiar logo, fondos, tipografía y hoja de estilos
mkdir -p "$WEBROOT/kikitalk"
cp -R "$HERE/assets/." "$WEBROOT/kikitalk/"
cp "$HERE/kikitalk.css" "$WEBROOT/kikitalk/kikitalk.css"

# 2. Cargar kikitalk.css después de los estilos de Element (solo una vez)
if ! grep -q 'kikitalk/kikitalk.css' "$WEBROOT/index.html"; then
  sed -i 's|</head>|<link rel="stylesheet" href="kikitalk/kikitalk.css"></head>|' "$WEBROOT/index.html"
fi
# Usar la versión web también en celulares (antes de que cargue Element)
if ! grep -q 'kikitalk/kikitalk-mobile.js' "$WEBROOT/index.html"; then
  sed -i 's|</head>|<script src="kikitalk/kikitalk-mobile.js"></script></head>|' "$WEBROOT/index.html"
fi

# 3. Nombre de la app en la pestaña del navegador y al instalarla
sed -i \
  -e 's|<title>Element</title>|<title>KiKiTalk</title>|' \
  -e 's|content="Element"|content="KiKiTalk"|g' \
  -e 's|<meta name="theme-color" content="#ffffff">|<meta name="theme-color" content="#8C0037">|' \
  "$WEBROOT/index.html"
sed -i \
  -e 's|"name": *"Element"|"name": "KiKiTalk"|' \
  -e 's|"short_name": *"Element"|"short_name": "KiKiTalk"|' \
  -e 's|"theme_color": *"#[0-9a-fA-F]*"|"theme_color": "#8C0037"|' \
  -e 's|"background_color": *"#[0-9a-fA-F]*"|"background_color": "#FFFADA"|' \
  "$WEBROOT/manifest.json"

# 4. Reemplazar los íconos (favicon, ícono de la app) por los de KiKiTalk.
#    Element usa nombres con hash (ej. 24.97ab000.png): se reemplaza cada uno por su tamaño.
for f in "$WEBROOT"/vector-icons/*.png; do
  size="$(basename "$f" | cut -d. -f1)"
  if [ -f "$HERE/assets/icons/$size.png" ]; then
    cp "$HERE/assets/icons/$size.png" "$f"
  fi
done
cp "$HERE/assets/icons/24.png" "$WEBROOT/favicon.ico" 2>/dev/null || true

echo "Marca KiKiTalk aplicada en $WEBROOT"
