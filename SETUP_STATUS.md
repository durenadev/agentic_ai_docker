# Estado del Setup - Agentic Moodle Docker

## 📊 Revisar Status Actual

### Comando rápido:
```bash
cd /Users/danielurena/Dev/agentic_ia_docker
docker compose exec agentic-harness python3 /app/setup.py status
```

### Qué significa cada campo:

```
────────────────────────────────────────────────────────────────────────
  Setup state
────────────────────────────────────────────────────────────────────────
  instance: /app/moodle                              ← Ruta de la instancia Moodle
  moodle_dir: /app/moodle/moodle                     ← Código fuente de Moodle
  docker_dir: /app/moodle/moodle-docker              ← Configuración Docker
  site_url: http://localhost:8000                    ← URL de Moodle después del install
  admin_username: admin                              ← Usuario admin
  admin_password: admin                              ← Contraseña admin
  
  phase1_complete: True                              ← ✓ Fase 1 completada
  devdocs_db: /app/_data/devdocs.db                  ← Base datos (50 MB)
  indexer_db: /app/_data/moodle-index.sqlite         ← Índice código (354 MB)
  
  → step 1 done, step 2 pending                      ← Status actual: necesita Moodle corriendo
```

---

## ✅ Estado Actual (20 Mayo 2026)

### Fase 1: ✓ COMPLETO
- ✓ Repositorios clonados (6 herramientas)
- ✓ Herramientas Python instaladas (venvs con pip)
- ✓ Herramienta PHP instalada (composer)
- ✓ Base de datos devdocs construida (50 MB)
- ✓ Índice de código Moodle construido (354 MB)
- ✓ Orchestrator config generado
- ✓ Workspace VSCode generado

### Fase 2: ⏳ PENDIENTE
Requiere:
1. Moodle corriendo (`./bin/up && ./bin/install`)
2. Sitemap crawl (autenticado)
3. Verificación final (orchestrator verify)

---

## 🚀 Completar Fase 2

### Paso 1: Traer Moodle (desde HOST, no desde contenedor)

```bash
# ⚠️ IMPORTANTE: Ejecutar DESDE TU MÁQUINA, NO desde dentro del contenedor

cd /Users/danielurena/Dev/agentic_ia_docker/moodle_src/moodle-docker

# Inicia stack Docker (5-10 minutos, descarga imágenes)
./bin/up

# Instala Moodle (3-5 minutos)
./bin/install

# Verifica que responda
curl -s http://localhost:8000 | head -30
```

### Paso 2: Ejecutar Phase 2 (desde contenedor)

Una vez que Moodle responde en `http://localhost:8000`:

```bash
# Terminal nueva
cd /Users/danielurena/Dev/agentic_ia_docker

# Ejecuta Phase 2
docker compose exec agentic-harness python3 /app/setup.py

# Responde "Y" a los prompts:
#   - "Bring up Moodle now?" → No (ya está corriendo)
#   - Sitemap crawl comenzará automáticamente
```

### Paso 3: Verificar Resultados

```bash
# Ver logs en vivo mientras corre
docker compose logs -f --tail=100 agentic-harness

# Cuando termine, verifica el status final
docker compose exec agentic-harness python3 /app/setup.py status
```

---

## 📋 Checklist: ¿Está todo listo?

```bash
# 1. Moodle corriendo
curl -s -o /dev/null -w "%{http_code}\n" http://localhost:8000
# Esperado: 200 o 301 (redirect a /admin/cli/install.php si no está instalado)

# 2. Base de datos construida
ls -lh /Users/danielurena/Dev/agentic_ia_docker/agentic_data/*.db
ls -lh /Users/danielurena/Dev/agentic_ia_docker/agentic_data/*.sqlite
# Esperado: devdocs.db (50 MB), moodle-index.sqlite (354 MB)

# 3. Herramientas instaladas
docker compose exec agentic-harness ls -la /app/ | grep agentic_
# Esperado: 6 directorios (agentic_devdocs, agentic_indexer, etc.)

# 4. Orchestrator configurado
docker compose exec agentic-harness cat /app/agentic_orchestrator/config.local.toml | head -20
# Esperado: rutas a devdocs_db, indexer_db, sitemap_run_dir

# 5. Estado completo
docker compose exec agentic-harness python3 /app/setup.py status
# Esperado: phase1_complete=True, phase2_complete=True
```

---

## 🧪 Usar las Herramientas

### Prueba rápida del Orchestrator

```bash
cd /Users/danielurena/Dev/agentic_ia_docker

docker compose exec agentic-harness bash -c '
  cd /app/agentic_orchestrator
  .venv/bin/agentic-orchestrator query \
    "add admin settings to a plugin" \
    --config ./config.local.toml \
    --route-mode auto \
    --json | head -80
'
```

### Abrir VSCode Workspace

```bash
# El workspace auto-generado está en:
open /Users/danielurena/Dev/agentic_ia_docker/agentic_data/moodle.code-workspace

# Esto abre VSCode con 3 carpetas:
#   - Agentic tools (ai)                  ← Aquí están las 6 herramientas
#   - Moodle source (main)                ← Código de Moodle
#   - moodle-docker (main)                ← Config Docker
```

---

## 🔧 Comandos Útiles

| Acción | Comando |
|--------|---------|
| Ver status | `docker compose exec agentic-harness python3 /app/setup.py status` |
| Ver logs vivos | `docker compose logs -f --tail=100 agentic-harness` |
| Reconstruir todo | `docker compose up -d --build agentic-harness` |
| Reset estado | `docker compose exec agentic-harness python3 /app/setup.py reset` |
| Traer Moodle | `cd moodle_src/moodle-docker && ./bin/up && ./bin/install` |
| Parar Moodle | `cd moodle_src/moodle-docker && ./bin/down` |
| Entrar en contenedor | `docker compose exec agentic-harness bash` |

---

## 📞 Troubleshooting

### "Moodle is not running at http://localhost:8000"
→ Ejecutar `cd moodle_src/moodle-docker && ./bin/up && ./bin/install`

### "Missing repos"
→ Git credentials no configuradas. Ver `.env` y verificar `GIT_HTTP_USERNAME` y `GIT_HTTP_TOKEN`

### "PHP extension mbstring not found"
→ Ya está corregido en Dockerfile (línea 25). Reconstruir: `docker compose up -d --build`

### "Sitemap crawl failed"
→ Verificar que Moodle está corriendo y reachable: `curl http://localhost:8000`

### "Orchestrator verify shows DEGRADED"
→ Normal si agentic_debug está skipped. Ver logs: `docker compose logs agentic-harness | grep -i debug`

---

## 📚 Referencias

- [Setup.py source](/app/setup.py) — Lógica de las 2 fases
- [Orchestrator config](/app/agentic_orchestrator/config.local.toml) — Rutas de DBs y tools
- [Docker Compose](/docker-compose.yml) — Configuración del servicio
- [Dockerfile](/dockerfile) — Imagen base con Python 3.12, PHP 8.4, Node.js
