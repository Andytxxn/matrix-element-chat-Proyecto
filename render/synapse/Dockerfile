# Synapse para Render.
# Render no permite archivos persistentes en el plan gratis, así que la
# configuración (homeserver.yaml y la clave de firma) se genera en cada
# arranque a partir de variables de entorno. Los mensajes y usuarios viven
# en la base de datos PostgreSQL de Render, que sí persiste.
FROM matrixdotorg/synapse:v1.167.0

COPY gen_config.py /render/gen_config.py
COPY start.sh /render/start.sh
RUN chmod +x /render/start.sh

ENTRYPOINT ["/render/start.sh"]
