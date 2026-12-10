# KiKiTalk · Plataforma de mensajería instantánea con Matrix + Element

<p align="center"><img src="element/branding/assets/kikitalk-logo.svg" alt="KiKiTalk" width="360"></p>

Proyecto de Computación en la Nube.

| Inicio de sesión | Chat |
|---|---|
| ![Inicio de sesión](docs/capturas/login.jpg) | ![Chat](docs/capturas/chat.jpg) |

**Integrantes:** Andrea Torres · Andrés Valdivieso

## Componentes
- **Synapse**: servidor Matrix (usuarios, salas, mensajes)
- **PostgreSQL**: base de datos
- **Element Web**: cliente web para chatear, con la marca **KiKiTalk** (logo, fondos y paleta propia). La configuración se genera al iniciar desde `.env`
- **Caddy**: proxy inverso con HTTPS automático y distribución de certificado local (`/cert`)
- **Synapse Admin (Ketesa)**: panel web de administración de usuarios, salas y multimedia. Ketesa es la versión mantenida de Synapse Admin
- **Dozzle**: visor en tiempo real de logs y métricas (CPU/RAM) de los contenedores, protegido con usuario y contraseña

## Despliegue en Windows (Automatizado con `setup.ps1`)

El script `setup.ps1` es **exclusivo para Windows (PowerShell)**, ya que detecta la IP y configura la regla del Firewall de Windows automáticamente.

1. Abre **Docker Desktop**.
2. En la raíz del proyecto, ejecuta en PowerShell:
   ```powershell
   .\setup.ps1
   ```
   *(Si Windows restringe la ejecución de scripts, usa: `powershell -ExecutionPolicy Bypass -File .\setup.ps1`)*
3. El asistente detectará tu IP local y te preguntará si deseas desplegar en **red local (LAN/Wi-Fi con `nip.io`)** o solo en **esta PC (`.localhost`)**.
4. La primera vez te pide la contraseña de PostgreSQL y la del panel de logs (si la dejas vacía genera una y te la muestra al final).
5. Si tu equipo cambia de red/IP más adelante, solo vuelve a ejecutar `.\setup.ps1` para actualizar los dominios sin perder datos ni contraseñas.

## Despliegue manual (Linux / macOS)

Si usas Linux o macOS, realiza la configuración inicial en 4 pasos (con Docker corriendo):

1. **Crear `.env`** a partir de `.env.example` (`cp .env.example .env`) y completar:
   ```env
   # Para uso local en 1 PC usa .localhost; para red LAN reemplaza por matrix.<TU_IP>.nip.io y chat.<TU_IP>.nip.io
   MATRIX_DOMAIN=matrix.localhost
   ELEMENT_DOMAIN=chat.localhost
   POSTGRES_PASSWORD=tu_contrasena_segura
   LOGS_USER=admin
   LOGS_PASSWORD_HASH='hash-de-tu-contrasena'
   ```
   El hash de la contraseña del panel de logs se genera con:
   ```bash
   docker run --rm caddy:2-alpine caddy hash-password --plaintext "tu-contrasena"
   ```
   Pégalo **entre comillas simples** (lleva signos `$`).
   *(Element genera su `config.json` automáticamente al iniciar usando el `MATRIX_DOMAIN` del `.env`).*

2. **Generar la configuración inicial de Synapse:**
   ```bash
   docker compose run --rm --no-deps -e SYNAPSE_SERVER_NAME=matrix.localhost -e SYNAPSE_REPORT_STATS=no synapse generate
   ```

3. **Configurar PostgreSQL y registro en `data/synapse/homeserver.yaml`:**
   Reemplaza la sección `database:` (SQLite) por PostgreSQL usando la misma contraseña del `.env`:
   ```yaml
   database:
     name: psycopg2
     args:
       user: synapse
       password: tu_contrasena_segura
       database: synapse
       host: postgres
       cp_min: 5
       cp_max: 10
   ```
   Y agrega al final del archivo (sin espacios al inicio):
   ```yaml
   enable_registration: true
   enable_registration_without_verification: true
   ```

4. **Construir la imagen de Element (KiKiTalk) y levantar los servicios:**
   ```bash
   docker compose up -d --build
   ```
   *(En modo LAN con firewall activo en Linux, habilita los puertos 80 y 443, ej. `sudo ufw allow 80,443/tcp`. Si cambia tu IP más adelante, actualiza `.env` y ejecuta `docker compose up -d --force-recreate`).*

## Accesos generados
Reemplaza `<ELEMENT_DOMAIN>` y `<MATRIX_DOMAIN>` por los dominios definidos en tu `.env`:
- **Chat (Element):** `https://<ELEMENT_DOMAIN>`
- **Descarga de certificado local:** `https://<ELEMENT_DOMAIN>/cert`
- **Panel de administración (Synapse Admin):** `https://admin.<ELEMENT_DOMAIN>` *(Homeserver URL: `https://<MATRIX_DOMAIN>`)*
- **Monitoreo y logs (Dozzle):** `https://logs.<ELEMENT_DOMAIN>` *(pide el usuario y la contraseña del panel de logs)*

### Crear usuario administrador (para Synapse Admin)
Con los contenedores encendidos, ejecuta y responde `yes` cuando pregunte `Make admin`:
```bash
docker compose exec synapse register_new_matrix_user http://localhost:8008 -c /data/homeserver.yaml
```

## Instalación del certificado local (para cargar imágenes y avatares)

Al usar HTTPS local (`tls internal`), los navegadores bloquean el *Service Worker* (necesario para ver imágenes y archivos adjuntos) hasta que confían en el certificado de Caddy.

Para instalarlo en cualquier PC o celular conectado a la red:
1. Descarga el certificado directamente desde **`https://<ELEMENT_DOMAIN>/cert`**.
2. Instálalo como **Certificado de CA / Entidad de certificación raíz de confianza**:
   - **Windows:** Doble clic a `root.crt` -> *Instalar certificado* -> *Usuario actual* -> *Colocar todos los certificados en el siguiente almacén* -> *Entidades de certificación raíz de confianza*.
   - **macOS:** Doble clic a `root.crt` para agregarlo a *Acceso a Llaveros* (*Keychain Access*) -> doble clic al certificado -> *Confiar* -> *Confiar siempre*.
   - **Linux (Ubuntu/Debian):** Copia `root.crt` a `/usr/local/share/ca-certificates/caddy-root.crt` y ejecuta `sudo update-ca-certificates`.
   - **Android:** *Ajustes -> Seguridad -> Cifrado y credenciales -> Instalar certificado -> Certificado de CA*.
   - **iOS:** Abrir el archivo para instalar el perfil y luego activarlo en *Configuración -> General -> Información -> Configuración de certificados de confianza*.
3. Reinicia el navegador y entra a `https://<ELEMENT_DOMAIN>`.

## Despliegue en la nube (Render)

El repositorio incluye un *Blueprint* (`render.yaml`) que crea 4 cosas en Render, todas en el plan gratis:

| Servicio | Qué es |
|---|---|
| `kikitalk-db` | Base de datos PostgreSQL (usuarios, salas y mensajes) |
| `kikitalk-synapse` | Servidor Matrix (Docker, `render/synapse/`) |
| `kikitalk-chat` | Element con la marca KiKiTalk, como sitio estático (`render/build-element.sh`) |
| `kikitalk-admin` | Synapse Admin (Ketesa), panel para gestionar usuarios, salas y multimedia (`render/build-admin.sh`) |

En Render no hacen falta Caddy ni el certificado local: Render da HTTPS con certificado válido. Dozzle se queda solo para el despliegue local (necesita acceso a Docker, que Render no da); en la nube, los logs y el uso de CPU/RAM se ven en las pestañas *Logs* y *Metrics* de cada servicio.

**Pasos:**
1. Crea una cuenta en [render.com](https://render.com) y conecta tu GitHub.
2. **New → Blueprint** → elige este repositorio → **Apply**.
3. Render te pide `ADMIN_PASSWORD`: es la contraseña del usuario administrador `admin` que se crea solo al primer arranque.
4. Espera a que los servicios terminen (Synapse tarda unos minutos la primera vez).
5. Revisa la URL que Render le dio a **kikitalk-synapse** (arriba, en su página). Si **no** es `https://kikitalk-synapse.onrender.com` (pasa si el nombre ya estaba ocupado), ve a **kikitalk-chat → Environment**, cambia `HOMESERVER_URL` por la URL real y haz **Manual Deploy**.
6. Abre la URL de **kikitalk-chat**, crea una cuenta y a chatear.
7. Para administrar, abre la URL de **kikitalk-admin** y entra con `admin` y la contraseña de `ADMIN_PASSWORD`. (Si cambiaste `HOMESERVER_URL` en el paso 5, cámbiala también en **kikitalk-admin**.)

**Límites del plan gratis (conviene contarlos en el informe):**
- Los servicios se duermen tras 15 minutos sin uso; la primera visita después tarda ~1 minuto en despertar.
- La base de datos gratis **caduca a los 30 días** (Render da 14 días más para pasarla a un plan pagado antes de borrarla).
- Las imágenes y archivos que se suban se pierden cuando Synapse se duerme o se reinicia (el plan gratis no tiene disco persistente). Los mensajes de texto sí se conservan.
- El registro está abierto (`ENABLE_REGISTRATION=true`) para que cualquiera pueda probarlo. Para cerrarlo, cámbialo a `false` en **kikitalk-synapse → Environment**.

## Personalización de la interfaz (KiKiTalk)

Todo lo visual está en `element/branding/` y se aplica igual en local (imagen Docker) y en Render:

| Archivo | Qué cambia |
|---|---|
| `element/config.template.json` | Nombre de la app, logo de inicio de sesión, fondo y **tema de colores** (`custom_themes`) |
| `element/branding/kikitalk.css` | Fondos de inicio de sesión, chats y pantalla de inicio, barra lateral y tipografía Fredoka |
| `element/branding/assets/` | Logo (`kikitalk-logo.svg`), íconos de la app, fondos (`bg-login.svg`, `bg-chat.svg`) y fuente |
| `element/branding/apply.sh` | Script que copia todo dentro de Element y cambia el título y los íconos |

Paleta: Raspberry `#8C0037` · Lipstick `#E94584` · Honey `#EF9300` · Lemon zest `#FFCD7C` · Butter cream `#FFFADA`.

Tras cambiar algo, en local ejecuta `docker compose up -d --build element`; en Render basta con subir el cambio a GitHub.

> Las clases CSS de Element pueden cambiar entre versiones. Por eso la versión de Element está fijada (`v1.12.36`); si la actualizas, revisa que los estilos se sigan viendo bien.

## Plan de trabajo
- [x] Repositorio y estructura base
- [x] Configuración e inicialización local y en red LAN
- [x] Desplegar los servicios con Docker
- [x] Pruebas en red local
- [x] Mejoras (Synapse Admin, Dozzle y script de despliegue `setup.ps1`)
- [x] Versiones fijas, contraseña para Dozzle y arreglo de permisos del script de Element
- [x] Interfaz personalizada KiKiTalk (logo, fondos y paleta)
- [x] Despliegue en la nube con Render
- [ ] Informe