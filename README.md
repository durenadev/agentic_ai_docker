# agentic_ia_docker

Este documento registra la configuración actual del entorno, las decisiones tomadas y el procedimiento operativo para ejecutar el stack con Docker.

## 1. Objetivo del proyecto

Levantar un contenedor de trabajo para ejecutar el bootstrap de tooling agentic de Moodle mediante setup.py, con acceso desde host al contenido de /app para inspección, edición y trazabilidad.

## 1.1 Comandos canónicos (30s)

Arranque normal (setup manual):

```bash
docker compose up -d --build
docker compose exec agentic-harness python3 /app/setup.py
```

Arranque automático (setup al iniciar):

```bash
RUN_SETUP_ON_START=1 docker compose up -d --build
```

Reset limpio:

```bash
docker compose down --remove-orphans -v
rm -rf agentic_data moodle_src
```

Si aún ves contenedores `moodle-docker_*`, pertenecen a otro proyecto Compose (`moodle-docker`) y no al stack actual. Límpialos por etiqueta:

```bash
docker ps -aq --filter label=com.docker.compose.project=moodle-docker | xargs -r docker rm -f
docker network ls -q --filter label=com.docker.compose.project=moodle-docker | xargs -r docker network rm
docker volume ls -q --filter label=com.docker.compose.project=moodle-docker | xargs -r docker volume rm
```

## 2. Estructura del workspace

- docker-compose.yml: orquestación del servicio principal.
- docker-compose.dev.yml: override opcional para desarrollo local (monta ./app en /app).
- dockerfile: imagen base con dependencias del sistema.
- app/: carpeta local opcional para desarrollo; solo se monta con docker-compose.dev.yml.
- agentic_data/: persistencia de datos generados por tooling.
- moodle_src/: código Moodle montado en /app/moodle.
- config/claude_settings.json: configuración opcional de Claude.
- .env: credenciales locales — **no versionado** (protegido por .gitignore).
- .env.example: plantilla de referencia versionable para nuevos colaboradores.
- .gitignore: excluye .env y datos generados del control de versiones.

## 3. Qué se preparó en la imagen (dockerfile)

La imagen construye sobre Python 3.12 slim e instala:

- Herramientas base: git, curl, unzip, sqlite3, libsqlite3-dev.
- Editores de texto: nano y vi (vim-tiny) disponibles en la consola del contenedor.
- PHP 8.4 y extensiones necesarias para agentic_debug.
- Composer (copiado desde la imagen oficial).
- Node.js 20 y Playwright Chromium.
- Claude Code CLI.
- GitHub CLI (gh).

También se configuró:

- Directorio de trabajo en /app.
- Variables de entorno base:
  - MOODLE_DOCKER_WWWROOT=/app/moodle
  - PYTHONUNBUFFERED=1
- Comando por defecto de imagen: python3 setup.py

### Editores disponibles en la consola

Puedes editar archivos dentro del contenedor usando:

- nano /ruta/al/archivo
- vi /ruta/al/archivo

Ambos están preinstalados.

## 4. Qué se preparó en docker-compose

Servicio principal: agentic-harness.

Configuración relevante:

- Volúmenes:
  - ./agentic_data -> /app/_data
  - ./moodle_src -> /app/moodle
  - ./config/claude_settings.json -> /root/.claude/settings.json
- Entorno:
  - MOODLE_DOCKER_WWWROOT=/app/moodle
  - MOODLE_SITE_URL=http://localhost:8000
  - PYTHONUNBUFFERED=1
  - GIT_TERMINAL_PROMPT=0
  - GIT_PRIVATE_HOST (por defecto git.in.moodle.com)
  - GIT_HTTP_USERNAME (opcional)
  - GIT_HTTP_TOKEN (opcional)
- Arranque:
  - Ejecuta python3 /app/setup.py.
  - Si se entregan GIT_HTTP_USERNAME y GIT_HTTP_TOKEN, configura credenciales HTTPS de Git antes de ejecutar setup.py.

## 5. Decisiones tomadas y motivos

1. Mantener setup.py como fuente única de verdad para repos requeridos.
- Se evitó duplicar listado de repos dentro de docker-compose para no desincronizar lógica.

2. No montar ./app sobre /app en el compose base.
- Permite que el contenido clonado en build desde dockerfile sea el que realmente use el contenedor.
- Evita ocultar /app de la imagen por bind mount.

3. Añadir override de desarrollo (docker-compose.dev.yml).
- Permite recuperar el bind mount ./app -> /app cuando se necesita edición en caliente desde host.
- Se activa solo bajo demanda para no romper el flujo normal.

4. Inyección de credenciales en runtime.
- No se hardcodean secretos en dockerfile ni en compose versionado.
- Se prioriza seguridad y portabilidad.

### Gestión de credenciales

- Las variables GIT_PRIVATE_HOST, GIT_HTTP_USERNAME y GIT_HTTP_TOKEN se leen desde el fichero .env y se inyectan como variables de entorno al contenedor.
- Al arrancar, si están presentes, se configura automáticamente ~/.git-credentials para git.in.moodle.com.
- Solo se usan para repos privados en git.in.moodle.com.
- Los repos de GitHub (github.com/durenadev) se asumen públicos y no requieren credenciales.
- Si necesitas usar repos privados de GitHub, deberás añadir variables y lógica similar en el futuro.

5. Mantener red moodle-docker_default.
- La red se define por nombre para integración con el entorno Moodle Docker.

## 6. Flujo recomendado de autenticación (repos privados)

Caso actual: los repos de tooling están en git.in.moodle.com como repos privados.

### Método actual (recomendado): fichero .env local

Docker Compose carga automáticamente el fichero `.env` de la raíz. Este fichero **no se versiona** (listado en .gitignore).

1. Crear token de solo lectura de repos en git.in.moodle.com.
2. Editar el fichero `.env` en la raíz del proyecto:

   ```
   GIT_PRIVATE_HOST=git.in.moodle.com
   GIT_HTTP_USERNAME=TU_USUARIO
   GIT_HTTP_TOKEN=TU_TOKEN
   ```

3. Arrancar stack:

   ```
   docker-compose down
   docker-compose up -d
   ```

4. Ver logs:

   ```
   docker-compose logs -f agentic-harness
   ```

Al arrancar el contenedor, si detecta GIT_HTTP_USERNAME y GIT_HTTP_TOKEN configurados, escribe automáticamente las credenciales en `/root/.git-credentials` (con permisos 600) antes de invocar setup.py.

### Referencia para nuevos colaboradores

Se incluye `.env.example` en el repositorio como plantilla documentada. Para configurar el entorno:

```
cp .env.example .env
# editar .env con valores reales
```

### Consideraciones de seguridad

- `.env` solo existe en disco local, nunca en el repositorio.
- El token no queda grabado en la imagen Docker, solo en la memoria del contenedor en runtime.
- `docker inspect` sobre el contenedor puede revelar variables de entorno: evitar en entornos compartidos.
- Usar tokens de solo lectura y rotarlos periódicamente.

## 7. Ejecución operativa

### Arranque normal (usa /app de la imagen)

- docker-compose up -d --build

### Arranque desarrollo (monta ./app en /app)

- docker-compose -f docker-compose.yml -f docker-compose.dev.yml up -d --build

Nota: en modo desarrollo, el bind mount de ./app vuelve a sobrescribir /app del contenedor.

### Estado

- docker-compose ps -a

### Logs del bootstrap

- docker-compose logs -f agentic-harness

### Acceso al contenedor

- docker-compose exec agentic-harness sh
- docker-compose exec agentic-harness bash -l
- docker exec -it moodle_agentic_harness sh
- docker exec -it moodle_agentic_harness bash -l

No es necesario usar el ID largo del contenedor.
Si necesitas validar nombres activos:

- docker-compose ps
- docker ps --format 'table {{.Names}}\t{{.Status}}\t{{.Image}}'

## 8. Qué se genera durante la ejecución

Dependiendo del progreso de setup.py:

- Configuración local de herramientas agentic.
- Índices y artefactos en /app/_data (persistidos en agentic_data).
- Verificaciones y posibles clones de repos requeridos definidos por setup.py.

### Workspace de VS Code

setup.py genera automáticamente **dos ficheros** `.code-workspace` en `agentic_data/`:

| Fichero | Rutas | Para usar con |
|---|---|---|
| `main.code-workspace` | Rutas internas del contenedor (`/app`, `/var/www/...`) | Claude Code **dentro** del harness |
| `host-main.code-workspace` | Rutas del host macOS (`/Users/danielurena/Dev/...`) | **VS Code local** en macOS |

Para abrir el workspace en VS Code local:

```bash
open agentic_data/host-main.code-workspace
# o desde VS Code: File → Open Workspace from File...
```

El workspace incluye tres carpetas raíz:
- `Agentic tools (ai)` → raíz del proyecto (`agentic_ia_docker/`)
- `Moodle source (main)` → `moodle_src/moodle`
- `moodle-docker (main)` → `moodle_src/moodle-docker`

## 9. Problemas encontrados y resolución aplicada

1. Extensión gh-copilot.
- Error por comando ya integrado en gh.
- Solución: eliminar instalación de extensión en dockerfile.

2. Red externa no encontrada.
- Error por external true sin red existente.
- Solución: ajustar definición de red para que Compose la gestione por nombre.

3. Cambio de repo en dockerfile no se reflejaba en runtime.
- Causa: bind mount ./app -> /app ocultaba el contenido clonado en build.
- Solución: eliminar mount de /app en compose base y crear override de desarrollo opcional.

4. Repos privados no accesibles.
- Causa: falta de credenciales válidas para clonación.
- Solución: preparar autenticación por variables de entorno previas al arranque.

## 10. Próximos pasos recomendados

1. Hacer fork del repositorio base y versionar allí ajustes de setup.py para URLs privadas.
2. Configurar TOOL_REPO_OVERRIDES en setup.py para apuntar a repos privados definitivos.
3. Mantener este README como bitácora de decisiones (fecha, cambio, motivo, impacto).

## 11. Registro de cambios

### 2026-05-21 — Workspace de VS Code para host

- setup.py ahora genera dos ficheros `.code-workspace` por ejecución.
- `main.code-workspace`: rutas internas del contenedor (sin cambios, para Claude Code).
- `host-main.code-workspace`: rutas del host macOS, listo para abrir directamente con VS Code local.
- Motivo: el workspace generado anteriormente usaba rutas de contenedor (`/app`, `/var/www/docker/...`) que VS Code del host no podía resolver.

### 2026-05-18 — Configuración inicial

- Se corrigieron errores de build por comandos obsoletos de gh.
- Se ajustó networking de Compose para evitar fallos de red externa.
- Se habilitó acceso host al directorio /app mediante bind mount.
- Se validó ejecución de setup.py en arranque del contenedor.
- Se incorporó preconfiguración opcional de credenciales Git HTTPS en runtime.

### 2026-05-19 — Gestión segura de credenciales

- Decisión: los repos de tooling pasaron a privados en git.in.moodle.com.
- Se creó `.env` local (no versionado) como única fuente de credenciales Git.
- Se creó `.env.example` como plantilla versionable para nuevos colaboradores.
- Se añadió `.gitignore` protegiendo `.env`, datos generados y artefactos de macOS.
- Se añadió `env_file: .env` en docker-compose.yml para carga automática sin exportar variables globales.
- Se eliminó duplicación de listado de repos en compose: setup.py es la única fuente de verdad.
- Motivo: evitar hardcodeo de secretos y mantener portabilidad entre entornos.

### 2026-05-19 — Soporte dual normal/dev para /app

- Se eliminó `./app:/app` del compose base para que el clon del dockerfile se use en runtime.
- Se creó `docker-compose.dev.yml` para activar `./app:/app` solo en modo desarrollo.
- Se validó la combinación con `docker-compose -f docker-compose.yml -f docker-compose.dev.yml config`.

## 12. Auto-setup y flujo automatizado

### ¿Cómo se controla la ejecución automática de setup.py?

El comportamiento se controla con la variable de entorno `RUN_SETUP_ON_START` del servicio `agentic-harness`.

- Valor por defecto: `0` (no ejecuta setup.py automáticamente).
- Si vale `1`, el contenedor espera a que el webserver responda y luego ejecuta `python3 /app/setup.py`.

### ¿Cómo se usa?

Arranque normal (setup manual):

```
docker compose up -d --build
docker compose exec agentic-harness python3 /app/setup.py
```

Arranque automatizado (setup.py se ejecuta solo):

```
RUN_SETUP_ON_START=1 docker compose up -d --build
```

También puedes fijar `RUN_SETUP_ON_START=1` en el archivo `.env`.

### Notas adicionales

- El servicio `moodle-src-init` asegura que Moodle y moodle-docker estén clonados antes de arrancar la infraestructura.
- Puedes combinar este modo con el override de desarrollo (`docker-compose.dev.yml`) si necesitas edición en caliente.

Registro de cambios recientes:

- 2026-05-20 — Corregida la documentación para reflejar el control real vía `RUN_SETUP_ON_START`.
- 2026-05-20 — Alineado README con puertos y versión de Python actuales del código.
