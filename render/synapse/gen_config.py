"""Genera homeserver.yaml, log.config y signing.key de Synapse desde variables de entorno.

Variables que usa (Render pone las de la base de datos solas gracias a render.yaml):
  RENDER_EXTERNAL_HOSTNAME  nombre público del servicio (lo pone Render)
  PORT                      puerto donde Render espera el tráfico (lo pone Render)
  POSTGRES_HOST, POSTGRES_PORT, POSTGRES_USER, POSTGRES_PASSWORD, POSTGRES_DB
  SYNAPSE_SECRET_SEED       secreto aleatorio del que salen todas las claves
  ENABLE_REGISTRATION       "true" para dejar que cualquiera cree su cuenta
"""
import base64
import hashlib
import hmac
import json
import os
import sys

DATA = os.environ.get("SYNAPSE_DATA_DIR", "/data")


def env(name, default=None):
    value = os.environ.get(name, default)
    if value is None or value == "":
        sys.exit(f"Falta la variable de entorno {name}")
    return value


seed = env("SYNAPSE_SECRET_SEED").encode()


def derive(label: str) -> bytes:
    # Cada secreto sale del mismo seed, así siguen iguales en cada reinicio.
    return hmac.new(seed, label.encode(), hashlib.sha256).digest()


def secret(label: str) -> str:
    return derive(label).hex()


server_name = env("SYNAPSE_SERVER_NAME", os.environ.get("RENDER_EXTERNAL_HOSTNAME"))
port = int(env("PORT", "8008"))
registration = env("ENABLE_REGISTRATION", "true").lower() in ("1", "true", "yes", "si", "sí")

config = {
    "server_name": server_name,
    "public_baseurl": f"https://{server_name}/",
    "pid_file": f"{DATA}/homeserver.pid",
    "listeners": [
        {
            "port": port,
            "bind_addresses": ["0.0.0.0"],
            "type": "http",
            "tls": False,
            "x_forwarded": True,
            "resources": [{"names": ["client"], "compress": False}],
        }
    ],
    "database": {
        "name": "psycopg2",
        # Render crea la base con collation en_US.UTF-8; Synapse pide "C".
        "allow_unsafe_locale": True,
        "args": {
            "host": env("POSTGRES_HOST"),
            "port": int(env("POSTGRES_PORT", "5432")),
            "user": env("POSTGRES_USER"),
            "password": env("POSTGRES_PASSWORD"),
            "dbname": env("POSTGRES_DB"),
            "cp_min": 1,
            "cp_max": 5,
        },
    },
    "log_config": f"{DATA}/log.config",
    "media_store_path": f"{DATA}/media_store",
    "signing_key_path": f"{DATA}/signing.key",
    "registration_shared_secret": secret("registration"),
    "macaroon_secret_key": secret("macaroon"),
    "form_secret": secret("form"),
    "report_stats": False,
    "enable_registration": registration,
    "enable_registration_without_verification": registration,
    # Servidor privado: sin federación con otros servidores Matrix.
    "federation_domain_whitelist": [],
    "trusted_key_servers": [],
    "suppress_key_server_warning": True,
    "max_upload_size": "20M",
    "url_preview_enabled": False,
}

os.makedirs(f"{DATA}/media_store", exist_ok=True)

# JSON es YAML válido, así no hace falta instalar nada más.
with open(f"{DATA}/homeserver.yaml", "w") as f:
    json.dump(config, f, indent=2)

with open(f"{DATA}/log.config", "w") as f:
    json.dump(
        {
            "version": 1,
            "formatters": {"simple": {"format": "%(asctime)s %(levelname)s %(name)s - %(message)s"}},
            "handlers": {"console": {"class": "logging.StreamHandler", "formatter": "simple"}},
            "root": {"level": "INFO", "handlers": ["console"]},
            "disable_existing_loggers": False,
        },
        f,
    )

# Clave de firma ed25519: 32 bytes derivados del seed, en base64 sin relleno.
key_seed = base64.b64encode(derive("signing-key")).decode().rstrip("=")
with open(f"{DATA}/signing.key", "w") as f:
    f.write(f"ed25519 a_render {key_seed}\n")

print(f"Configuración de Synapse lista para {server_name} (puerto {port}, registro abierto: {registration})")
