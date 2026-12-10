# Element Web con la marca KiKiTalk (logo, fondos y paleta de colores).
FROM vectorim/element-web:v1.12.36

USER root

COPY branding /opt/kikitalk
COPY config.template.json /opt/kikitalk/config.template.json
COPY docker-entrypoint.d/18-kikitalk-config.sh /docker-entrypoint.d/18-kikitalk-config.sh

# Aplica la marca una sola vez al construir la imagen. El permiso de ejecución
# se da aquí, así el script funciona igual en Windows, Linux y macOS.
RUN sh /opt/kikitalk/apply.sh /app \
 && chmod 755 /docker-entrypoint.d/18-kikitalk-config.sh
