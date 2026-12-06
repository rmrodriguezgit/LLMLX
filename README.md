<p align="center"><img src="assets/AppIcon-256.png" width="128" alt="LocalLLM"></p>

# LLMLX

**LocalLLM**: una app nativa de barra de menú para macOS (Apple Silicon) que hace de gateway de inferencia local sobre Ollama. Perfila el hardware, elige el modelo y los parámetros que caben en tu Mac, protege la RAM frente al swap, registra cada token en SQLite y se actualiza sola desde este repositorio Git.

Está calibrada para un **Apple M3 con 16 GB** de memoria unificada y escala de forma automática a Macs de 8 GB a 192 GB.

**Accesos rápidos:**
- [Instalar o actualizar la app](#0-instalar-o-actualizar-la-app)
- [Panel web](#panel-web-chat-métricas-memoria-perfil)
- [¿Para qué sirve Git aquí?](#para-qué-sirve-la-parte-de-git)
- [Cómo usarlo desde tus apps](#5-cómo-usarlo-desde-otras-apps)

---

## 0. Instalar o actualizar la app

### Primera instalación o reemplazo por una versión nueva

Ejecuta un solo comando desde la carpeta del repo:

```bash
cd ~/Documents/LLMLX && git pull && ./scripts/install_app.sh
```

El script hace esto:

1. Compila la app en Release (arm64).
2. Compila el panel TypeScript.
3. Descarga el **Ollama oficial** y verifica su checksum.
4. Genera `dist/LocalLLM-M3.dmg`.
5. Cierra la app que esté abierta. Antes deja terminar las peticiones en curso.
6. Reemplaza `/Applications/LocalLLM.app` y la vuelve a abrir.

Tus datos se conservan: métricas, modelo elegido, repositorio local y modelos descargados.

> Usa el Ollama oficial (sin `OLLAMA_BIN`). El de Homebrew no trae `libollama_xgrammar`, así que las peticiones con *structured output* / JSON schema fallan con 501.

Si prefieres hacerlo a mano:

```bash
./build_dmg.sh                                   # 1. genera dist/LocalLLM-M3.dmg
osascript -e 'tell application id "com.llmlx.localllm" to quit'   # 2. cierra la app
open dist/LocalLLM-M3.dmg                        # 3. arrastra LocalLLM a Aplicaciones → Reemplazar
xattr -dr com.apple.quarantine /Applications/LocalLLM.app       # 4. (si macOS la bloquea)
open /Applications/LocalLLM.app                  # 5. ábrela
```

Comprueba la versión instalada en la última línea del menú de la barra (`LocalLLM v1.0.N (commit)`) o con:

```bash
curl -s http://127.0.0.1:11500/health | grep displayVersion
```

### Actualizaciones del día a día: no hace falta reinstalar

Normalmente basta con `git push` a este repo. La app instalada revisa GitHub cada 15 minutos y se actualiza sola (ver [¿Para qué sirve Git aquí?](#para-qué-sirve-la-parte-de-git)). Solo hace falta reinstalar con `install_app.sh` en estos casos:

- Cambia el Ollama embebido.
- Cambian `Info.plist` o el icono.
- El Mac no tiene Xcode Command Line Tools y por tanto no puede recompilar solo.

### Panel web (chat, métricas, memoria, perfil)

Ábrelo en `http://127.0.0.1:11500/dashboard/`, o con el botón **Admin** del menú. Es una app TypeScript sin dependencias en tiempo de ejecución, con tema claro y oscuro:

| Sección | Qué muestra |
|---|---|
| **Chat** | Chat tipo ChatGPT con el modelo local: historial de conversaciones a la izquierda (agrupado por fecha, búsqueda, renombrar, eliminar), streaming con fase en vivo (procesando prompt / razonando / escribiendo), razonamiento plegable, selector de modelo, instrucciones del sistema, detener, regenerar, editar y reenviar. Cada respuesta muestra tok/s, TTFT, tokens de entrada y salida, duración y un desglose (cola, carga del modelo, evaluación del prompt, generación). Las conversaciones se guardan en el navegador |
| **Métricas** | Peticiones, tokens de entrada y salida, tok/s, TTFT p50/p95, rechazos; gráficas por intervalo (1 h, 24 h, 7 d, 30 d); uso por modelo y por app; últimas peticiones; incidentes |
| **Memoria** | Composición en vivo (pesos / KV-cache / macOS / libre) con la línea del umbral del breaker; RAM disponible y swap de los últimos 15 min; modelos cargados en Metal |
| **Perfil de hardware** | Chip, núcleos CPU/GPU, RAM, plan elegido y su justificación, presupuesto Metal, variables de Ollama y **selector de modelo** |
| **Actualizaciones** | Explicación de Git, estado, último cambio recibido, versión en ejecución y botón "Buscar actualizaciones ahora" |

El código está en `web/src/*.ts`. Para modificarlo:

```bash
cd web && npm install && npm run build   # typecheck + bundle → web/dist (se commitea)
```

Tras un `git push`, la app instalada sirve el panel nuevo desde su clon del repo, sin recompilar nada.

### Elegir proveedor y modelo

En el menú de la barra, el bloque **Proveedor de LLM** tiene dos selectores:

- **Proveedor**: *Local en este Mac (Ollama) · predeterminado* o cualquier API habilitada en **Admin → Proveedores LLM** (LocalIA, ChatGPT, Claude…). Es lo que reciben todas las apps que piden `"default"`, `"local"` o un alias.
- **Modelo**: los modelos de Ollama (con **Automático**) o los modelos de la API elegida (pasa a ser su modelo predeterminado).

Debajo, una frase indica qué está usando ahora cada app. El menú escribe el mismo `providers.json` que Admin, y los cambios hechos en Admin aparecen en el menú en un segundo. Para añadir o editar proveedores usa *Proveedor → Añadir o editar proveedores…* o el botón **Admin**.

Para el modelo local también puedes usar **Perfil de hardware → Elegir modelo**:

- **Automático**: usa el modelo que el profiler elige para tu Mac (`qwen3:8b` en 16 GB).
- **Cualquier modelo instalado**: pasa a ser el destino de `"model": "default"`, `"local"` y de los alias (`gpt-4o`…). La elección se guarda y sobrevive a reinicios.

Si una app pide un modelo instalado por su nombre exacto (por ejemplo `qwen3.5:4b`), se respeta ese nombre. El menú lo indica con *"Última petición usó: …"* y la línea *"En memoria:"* muestra lo que realmente está cargado en la GPU.

### Proveedores LLM: Ollama local, LocalIA, ChatGPT, Claude…

Abre **Proveedores LLM** en el panel (`http://127.0.0.1:11500/dashboard/#/proveedores`). Ahí puedes añadir, probar y activar proveedores sin recompilar ni reinstalar la app:

| Tipo | Para qué | URL base típica |
|---|---|---|
| `ollama` | El Ollama embebido en este Mac (id `local`, siempre activo) | — |
| `openai` | Cualquier API compatible con OpenAI: ChatGPT, **LocalIA** (servidor Ubuntu), LM Studio, vLLM, OpenRouter, otro Ollama (`http://host:11434/v1`) | `https://api.openai.com/v1`, `https://192.168.4.59:8443/v1` |
| `anthropic` | Claude con la API nativa de Messages | `https://api.anthropic.com` |
| `ollama-remote` | Otro servidor Ollama por su API nativa (`/api/chat`, `/api/tags`), p. ej. **Nano** (`nano.quantlabs.site`), cuyo proxy no expone `/v1` | `http://nano.quantlabs.site:8080`, `http://host:11434` |

Cómo se elige el destino de cada petición:

- `"model": "claude/claude-opus-5-5"`, `"openai/gpt-5"`, `"localia/qwen3:8b"` → ese proveedor y modelo.
- `"model": "claude"` → el modelo predeterminado de ese proveedor.
- Un modelo que aparece en la lista de un proveedor activo (`"claude-opus-5-5"`) → ese proveedor.
- `"default"`, sin modelo o un alias (`gpt-4o`…) → el **proveedor predeterminado** (por defecto, `local`).
- `"local/…"` o cualquier otro nombre → Ollama en este Mac, como antes.

Los formatos se traducen solos: una app que habla OpenAI (`/v1/chat/completions`) u Ollama (`/api/chat`, `/api/generate`) puede usar Claude, con streaming, herramientas (*tool calling*), imágenes y razonamiento; y las métricas registran tokens, TTFT y tok/s igual que en local. `GET /v1/models` incluye los modelos remotos como `<id>/<modelo>`. Las peticiones remotas no ocupan slots de Ollama ni las bloquea el breaker de memoria.

La configuración vive en `~/Library/Application Support/LocalLLM/providers.json` (permisos 600, fuera de Git porque guarda las claves). Si lo editas a mano, se aplica en la siguiente petición. Ejemplo:

```json
{
  "version": 1,
  "defaultProvider": "local",
  "providers": [
    { "id": "local", "type": "ollama", "name": "Ollama en este Mac", "enabled": true },
    { "id": "localia", "type": "openai", "name": "LocalIA", "enabled": true,
      "baseUrl": "https://127.0.0.1:8443/v1", "apiKey": "<clave de LocalIA>", "defaultModel": "qwen3:8b",
      "caCertPath": "~/.localia/localia-root-ca.crt" },
    { "id": "openai", "type": "openai", "name": "ChatGPT", "enabled": true,
      "baseUrl": "https://api.openai.com/v1", "apiKey": "sk-…", "defaultModel": "gpt-5" },
    { "id": "claude", "type": "anthropic", "name": "Claude", "enabled": true,
      "apiKey": "sk-ant-…", "defaultModel": "claude-opus-5-5", "models": ["claude-sonnet-5-5", "claude-haiku-5-5"] }
  ]
}
```

Campos opcionales: `models` (más modelos para los selectores), `headers` (cabeceras extra), `caCertPath` (CA propia, p. ej. la de LocalIA), `allowInsecureTLS` (solo pruebas), `timeoutSeconds`, `maxTokens` (Claude exige `max_tokens`; por defecto 16000, o 64000 en streaming) y `refusalFallbacks` (en Claude Opus 5.5, Sonnet 5.5, Opus 5 y Fable 5.x activa el reintento automático del servidor cuando el modelo rechaza una petición; ponlo en `false` para desactivarlo).

Seguridad: la API nunca devuelve las claves (solo `…abcd`). Solo el propio panel o clientes sin cabecera `Origin` pueden cambiar proveedores. Si cambias la URL base o el tipo de un proveedor, debes volver a escribir su clave para que no pueda redirigirse a otro servidor.

**LocalIA desde fuera de su red:** el puerto 8443 solo escucha en `192.168.4.59`. Desde otra red, abre un túnel por Tailscale y usa `https://127.0.0.1:8443/v1` (el certificado también es válido para `127.0.0.1` y `localhost`):

```bash
ssh -N -L 8443:192.168.4.59:8443 salaf008@100.87.109.82
```

Copia la CA del servidor (`localia-root-ca.crt`) a este Mac e indica su ruta en **Certificado CA**. La clave de LocalIA se crea con `POST /api/v1/admin/keys` en el servidor.

### ¿Para qué sirve la parte de Git?

Git sirve para que **tu app instalada se mantenga al día sola**, sin reinstalar el `.dmg`:

1. Cada 15 minutos (o al pulsar **Buscar actualizaciones ahora**), la app mira si hay commits nuevos en `github.com/rmrodriguezgit/LLMLX`.
2. Si cambió **`config/profiles.json`** (modelos por tipo de Mac, límites de RAM, alias, orígenes web permitidos…), se aplica **al instante**, sin cortar peticiones.
3. Si cambió el **panel web** (`web/dist`), se sirve la versión nueva de inmediato.
4. Si cambió el **código Swift**, la app lo compila en segundo plano con los núcleos de eficiencia, prueba el binario nuevo y **se reemplaza sola** sin cortar peticiones. Si la compilación o la prueba fallan, vuelve a la versión anterior y lo registra como incidente.

En la práctica: `git push` desde cualquier Mac actualiza todos los Macs que tengan LocalLLM instalado. Si no lo necesitas, desactívalo con `"updater": { "enabled": false }` en `config/profiles.json`.

---

## 1. Arquitectura

```mermaid
flowchart LR
    subgraph Clients["Apps cliente"]
        PY[Python / OpenAI SDK]
        JS[Node.js]
        IDE[IDEs / Xcode / Cursor]
        AG[Agentes]
    end

    subgraph App["LocalLLM.app (MenuBarExtra, LSUIElement)"]
        GW["InferenceGateway<br/>SwiftNIO · N event loops<br/>:11500 SO_REUSEPORT"]
        ADM["AdmissionController<br/>cola de prioridad<br/>capacidad = NUM_PARALLEL"]
        MM["MemoryMonitor<br/>host_statistics64 +<br/>DispatchSource pressure"]
        HP["HardwareProfiler<br/>sysctl + IOKit + Metal"]
        TT["TokenTracker<br/>SQLite WAL"]
        GU["GitAutoUpdater<br/>fetch/pull --ff-only<br/>build en E-cores"]
        CS["ConfigStore<br/>profiles.json (hot-reload)"]
        UI["MenuBarApp (SwiftUI)"]
    end

    OL["ollama serve (proceso hijo)<br/>127.0.0.1:11501 · Metal<br/>NUM_PARALLEL · KV q8_0 · FA"]
    GH[("github.com/rmrodriguezgit/LLMLX")]

    PY & JS & IDE & AG -->|"/v1/* OpenAI · /api/* Ollama"| GW
    GW -->|"1 · ¿breaker abierto? → 429"| MM
    GW -->|"2 · slot por prioridad"| ADM
    GW -->|"3 · proxy streaming SSE/NDJSON"| OL
    GW -->|"4 · tokens, TTFT, tok/s"| TT
    HP -->|ModelPlan| OL
    HP -->|umbral RAM| MM
    MM -->|"purga KV/pesos (keep_alive=0)"| OL
    CS --> HP
    GU <-->|"cada 15 min / POST /v1/system/git-sync"| GH
    GU -->|"Nivel 1: config/ → reload"| CS
    GU -->|"Nivel 2: Sources/ → build → health-check → blue/green"| App
    UI -.lee.-> GW & MM & TT & GU & HP
```

Flujo de una petición de inferencia:

1. **Origin check**: si la petición trae cabecera `Origin` de una web que no está en `allowedOrigins`, se rechaza con 403. Los SDK, curl y los IDE no envían `Origin`.
2. **Memory Guard**: si la RAM disponible está por debajo del umbral del perfil (1.8 GiB en 16 GB), responde `429` con `Retry-After`.
3. **Admisión**: espera un slot libre (capacidad = `OLLAMA_NUM_PARALLEL`). El orden es `X-Priority: high > normal > low` y FIFO dentro de cada clase. Si la cola está llena responde `429`; si se agota el tiempo de espera, `503`.
4. **Enrutado**: `gpt-4o`, `default`, `local`, etc. → modelo auto-seleccionado. Si pides un modelo que ya está instalado, se usa ese.
5. **Proxy**: hace streaming línea a línea hacia el cliente. Si el cliente se desconecta, se cancela la petición a Ollama y el slot queda libre.
6. **Telemetría**: los contadores exactos del motor se guardan en SQLite en un hilo aparte, así que no bloquean la respuesta.

### Actualización automática

```
fetch origin/main ──► ¿cambió? ──no──► fin
        │sí
        ▼
pull --ff-only ──► ¿config/? ──► validar + hot-reload (sin cortar conexiones)
        │              └─ inválido ─► git reset --hard ORIG_HEAD + incidente
        ▼
¿Sources/ o Package.swift?
        ▼
taskpolicy -b swift build -c release -j <E-cores>    (QoS background → núcleos de eficiencia)
        │ falla ─► reset --hard ORIG_HEAD + incidente + commit marcado como malo
        ▼
candidato --health-check en puerto efímero (≤10 s) ── falla ─► rollback
        ▼
symlink bin/current (rename atómico)
        ▼
blue/green: nuevo proceso enlaza :11500 (SO_REUSEPORT) y adopta Ollama (sin recargar el modelo)
        ▼ SIGUSR1 "listo"
el proceso viejo cierra el listener, drena las peticiones en vuelo y sale
```

---

## 2. Árbol del proyecto

```
LLMLX/
├── Package.swift                      # SwiftPM: ejecutable LocalLLM (macOS 13+, swift-nio)
├── build_dmg.sh                       # Release arm64 → .app → panel + Ollama + icono → firma → LocalLLM-M3.dmg
├── assets/
│   ├── AppIcon.icns                   # Icono de la app y del volumen del DMG
│   └── AppIcon-1024.png / -256.png
├── config/
│   └── profiles.json                  # Configuración remota (hot-reload vía Git)
├── scripts/
│   ├── install_app.sh                 # Compila y reemplaza /Applications/LocalLLM.app
│   ├── make_icon.swift / make_icns.sh # Dibuja el icono con CoreGraphics y genera el .icns
│   └── embed_config.sh                # Regenera EmbeddedConfig.swift desde profiles.json
├── web/                               # Panel TypeScript (servido en /dashboard/)
│   ├── src/main.ts, api.ts, charts.ts, ui.ts, format.ts, types.ts
│   ├── src/views/metrics.ts, memory.ts, profile.ts, system.ts
│   ├── index.html, styles.css
│   └── dist/                          # Build commiteado (la app lo sirve sin Node)
└── Sources/LocalLLM/
    ├── MenuBarApp.swift               # @main, modos --headless/--health-check, UI SwiftUI
    ├── AppCoordinator.swift           # Ciclo de vida, hot-reload, blue/green, payloads, Launcher
    ├── HardwareProfiler.swift         # sysctlbyname + IOKit (AGXAccelerator) + Metal → ModelPlan
    ├── MemoryMonitor.swift            # host_statistics64 + vm.swapusage + memory pressure → breaker
    ├── AdmissionController.swift      # Cola de prioridad con timeout/cancelación
    ├── InferenceGateway.swift         # Servidor HTTP SwiftNIO, proxy streaming, endpoints sistema
    ├── TokenTracker.swift             # SQLite WAL + extractor de usage (SSE/NDJSON)
    ├── OllamaProcessManager.swift     # Proceso hijo supervisado, env por perfil, pull/warmup/unload
    ├── GitAutoUpdater.swift           # Sync, build en E-cores, health-check, swap atómico, rollback
    ├── ConfigStore.swift              # Esquema + validación + hot-reload de profiles.json
    ├── ProviderStore.swift            # providers.json: proveedores LLM, enrutado, TLS con CA propia
    ├── ProviderProxy.swift            # Traducción OpenAI ↔ Anthropic ↔ Ollama (streaming, tools, uso)
    ├── EmbeddedConfig.swift           # Copia embebida de profiles.json (último recurso)
    └── Support.swift                  # Paths, logging, ProcessRunner, JSON, Locked<T>
```

Archivos en tiempo de ejecución (`~/Library/Application Support/LocalLLM/`):

| Ruta | Contenido |
|---|---|
| `repo/` | Clon local de este repositorio (se siembra desde el `.dmg` y luego sigue a `origin/main`) |
| `telemetry.sqlite` (+`-wal`) | Tabla `requests` (cada petición) e `incidents` (breaker, rollbacks, hand-offs) |
| `bin/LocalLLM-<sha>`, `bin/current` | Binarios auto-compilados y el symlink activo |
| `ollama.pid.json` | PID y hash de configuración del Ollama gestionado (para adoptarlo en el hand-off) |
| `updater-state.json` | Último commit, último resultado y commits marcados como malos |
| `model-override.json` | Modelo elegido manualmente (si existe) |
| `providers.json` | Proveedores LLM (Ollama local, LocalIA, OpenAI, Claude…) y sus claves; permisos 600 |

Logs en `~/Library/Logs/LocalLLM/`: `localllm.log`, `ollama.log` y `auto-update-build.log`.

---

## 3. Matriz de hardware → modelo

| RAM | Perfil | Modelo (Q4_K_M) | num_ctx | NUM_PARALLEL | Presupuesto Metal | Breaker |
|---|---|---|---|---|---|---|
| 8 GB | `apple-8gb` | `qwen3:4b` / `llama3.2:3b` | 4096 | 1 | ~5.3 GiB | < 1.0 GiB |
| **16 GB** | **`apple-16gb`** | **`qwen3:8b` / `qwen2.5:7b`** | **8192** | **2** | **~10.75 GiB** | **< 1.8 GiB** |
| 24–48 GB | `apple-24-48gb` | `qwen2.5-coder:14b` / `qwen3:8b-q8_0` | 16384 | 4 | ~20 GiB | < 3 GiB |
| 64–96 GB | `apple-64-96gb` | `qwen3:32b` | 32768* | 6 | ~46 GiB | < 6 GiB |
| 128 GB+ | `apple-128gb-plus` | `llama3.3:70b` | 32768 | 6 | ~96 GiB | < 10 GiB |

Todos los perfiles usan `OLLAMA_KV_CACHE_TYPE=q8_0`, `OLLAMA_FLASH_ATTENTION=1`, `num_gpu=999` y `OLLAMA_MAX_LOADED_MODELS=1`.

El profiler no aplica la tabla a ciegas. Calcula `pesos + KV(paralelo × ctx × bytes/token) + buffers` y lo compara con `min(presupuesto del perfil, Metal recommendedMaxWorkingSetSize, RAM − 4 GiB)`. Si el plan no cabe, reduce `num_ctx`, después el paralelismo y, como último paso, baja de perfil. (*) Por ejemplo, el perfil de 64 GB baja a 16k de contexto para caber. Cada decisión queda explicada en `GET /v1/hardware-profile`.

Puedes forzar un perfil o un modelo con `LOCALLLM_FORCE_PROFILE` y `LOCALLLM_FORCE_MODEL`.

---

## 4. API

Base URL: `http://127.0.0.1:11500`

| Método | Ruta | Descripción |
|---|---|---|
| POST | `/v1/chat/completions`, `/v1/completions` | OpenAI compatible (stream o no); con conteo de tokens |
| POST | `/api/chat`, `/api/generate` | Ollama nativo; con conteo de tokens y tiempos del motor |
| * | `/api/*`, `/v1/models`, `/v1/embeddings`… | Proxy transparente a Ollama |
| GET | `/v1/hardware-profile` | Hardware detectado, plan elegido, razones, env de Ollama, RAM actual |
| GET | `/v1/metrics?window=1h\|24h\|7d\|session\|all` | Totales, por cliente/modelo/endpoint, p50/p95 TTFT y tok/s, últimas peticiones, incidentes |
| POST | `/v1/system/git-sync` | Sincroniza ya (`200` si terminó; `202` si quedó compilando) |
| GET | `/v1/system/git-status` | Estado del actualizador |
| POST | `/v1/system/reload-config` | Recarga `profiles.json` en caliente |
| GET | `/health` | Health-check (incluye `displayVersion`) |
| GET | `/dashboard/` | Panel web |
| GET | `/v1/metrics/timeseries?window=1h\|24h\|7d\|30d` | Series por intervalo para gráficas |
| GET | `/v1/system/memory` | Memoria en vivo + historial de 15 min |
| GET | `/v1/system/models` | Modelo activo, automático, elegido, instalados y cargados |
| POST | `/v1/system/model` | `{"model": "qwen3.5:4b"}` elige modelo; `{"model": null}` vuelve a automático |
| GET | `/v1/system/providers` | Proveedores LLM configurados (claves enmascaradas) |
| PUT | `/v1/system/providers` | Reemplaza la configuración de proveedores (`{"defaultProvider": …, "providers": […]}`) |
| POST | `/v1/system/providers/test` | `{"id": "claude"}` o `{"provider": {…}}`: prueba la conexión y lista modelos |

Cabeceras opcionales:
- `X-Client-App: mi-agente` identifica al cliente en las métricas. Sin ella se usa el producto del `User-Agent`.
- `X-Priority: high|normal|low` fija la prioridad en la cola. También se puede definir por app en `routing.clientPriorities`.

```python
from openai import OpenAI
client = OpenAI(base_url="http://127.0.0.1:11500/v1", api_key="local",
                default_headers={"X-Client-App": "mi-script", "X-Priority": "high"})
for chunk in client.chat.completions.create(model="default", stream=True,
        messages=[{"role": "user", "content": "Hola"}]):
    print(chunk.choices[0].delta.content or "", end="")
```

```bash
curl http://127.0.0.1:11500/v1/metrics?window=24h
curl http://127.0.0.1:11500/v1/hardware-profile
curl -X POST http://127.0.0.1:11500/v1/system/git-sync
```

### Precisión de la telemetría
- **`/api/chat`, `/api/generate`**: `prompt_eval_count`, `eval_count`, `prompt_eval_duration`, `eval_duration` y `load_duration` vienen del motor, también en el chunk final `done:true` del stream. `tok/s = eval_count / eval_duration`.
- **`/v1/*`**: en modo stream, el gateway inyecta `stream_options.include_usage=true` para recibir los conteos exactos del motor. Si el cliente no lo había pedido, ese chunk se le oculta. La API OpenAI de Ollama no expone duraciones, así que TTFT y tok/s se miden en el gateway con reloj monotónico (`timing_source = gateway`). En modo no-stream se guardan los tokens, pero no TTFT ni tok/s.

---

## 5. Cómo usarlo desde otras apps

LocalLLM expone dos APIs en `http://127.0.0.1:11500`:

| API | Base URL | Úsala con |
|---|---|---|
| OpenAI compatible | `http://127.0.0.1:11500/v1` | SDK `openai` (Python/JS), LangChain, Vercel AI SDK, IDEs, cualquier cliente "OpenAI-compatible" |
| Ollama nativa | `http://127.0.0.1:11500` | librerías `ollama` (Python/JS), apps que ya hablan con Ollama |

Reglas comunes a todos los lenguajes:

- **API key**: no hace falta. Los SDK exigen que haya una, así que pon cualquier valor, por ejemplo `"local"`.
- **Modelo**: usa `"default"`, `"local"` o cualquier alias de `routing.aliases`, como `gpt-4o`. Todos van al modelo que la app eligió para tu Mac (`qwen3:8b` en un M3 de 16 GB). Si pides el nombre exacto de un modelo instalado (`qwen2.5:7b`), se usa ese.
- **`X-Client-App: nombre-de-tu-app`**: la recomiendo. Así tus peticiones aparecen separadas en `GET /v1/metrics`.
- **`X-Priority: high | normal | low`**: es opcional. Usa `high` en la UI interactiva y `low` en los trabajos batch.
- **Errores a manejar**:

  | Código | Cuándo pasa | Qué hacer |
  |---|---|---|
  | `429` + `Retry-After` | Poca RAM (circuit breaker) o cola llena | Reintentar tras esos segundos |
  | `503` | Ningún slot quedó libre a tiempo | Reintentar |
  | `403` | Petición web desde un `Origin` no permitido | Ver [Apps web](#react--vue--apps-web-en-el-navegador) |

- **Variables de entorno**: los SDK oficiales de OpenAI leen estas dos. Con ellas muchas herramientas funcionan sin tocar código:

  ```bash
  export OPENAI_BASE_URL=http://127.0.0.1:11500/v1
  export OPENAI_API_KEY=local
  ```

- **Comprobar que está corriendo**: `GET /health` devuelve `{"status":"ok", "model": ..., "engine": ...}`.

### Python

```bash
pip install openai        # o: pip install ollama / langchain-openai / httpx
```

**SDK de OpenAI (streaming):**

```python
from openai import OpenAI

client = OpenAI(
    base_url="http://127.0.0.1:11500/v1",
    api_key="local",
    default_headers={"X-Client-App": "mi-script-python", "X-Priority": "high"},
    max_retries=3,            # el SDK ya reintenta 429/503 respetando Retry-After
)

stream = client.chat.completions.create(
    model="default",
    messages=[{"role": "user", "content": "Explícame qué es la memoria unificada"}],
    stream=True,
)
for chunk in stream:
    if chunk.choices and chunk.choices[0].delta.content:
        print(chunk.choices[0].delta.content, end="", flush=True)
```

**Async + concurrencia** (el gateway encola y prioriza; no hace falta limitar en el cliente):

```python
import asyncio
from openai import AsyncOpenAI

client = AsyncOpenAI(base_url="http://127.0.0.1:11500/v1", api_key="local",
                     default_headers={"X-Client-App": "batch-worker", "X-Priority": "low"})

async def ask(q: str) -> str:
    r = await client.chat.completions.create(model="default", messages=[{"role": "user", "content": q}])
    return r.choices[0].message.content

async def main():
    answers = await asyncio.gather(*(ask(f"Resume el tema {i}") for i in range(10)))
    print(answers)

asyncio.run(main())
```

**Librería `ollama` (API nativa, con tiempos exactos del motor):**

```python
from ollama import Client

client = Client(host="http://127.0.0.1:11500", headers={"X-Client-App": "mi-script-ollama"})
for part in client.chat(model="default", messages=[{"role": "user", "content": "Hola"}], stream=True):
    print(part["message"]["content"], end="", flush=True)
```

**LangChain:**

```python
from langchain_openai import ChatOpenAI

llm = ChatOpenAI(base_url="http://127.0.0.1:11500/v1", api_key="local", model="default",
                 default_headers={"X-Client-App": "langchain-agent"})
print(llm.invoke("¿Qué es RAG?").content)
```

**Embeddings** (necesitas un modelo de embeddings instalado, por ejemplo `ollama pull nomic-embed-text`):

```python
emb = client.embeddings.create(model="nomic-embed-text", input=["hola mundo"])  # cliente OpenAI de arriba
```

### Node.js (y Bun / Deno)

```bash
npm install openai        # o: npm install ollama / ai @ai-sdk/openai-compatible
```

**SDK de OpenAI:**

```js
import OpenAI from "openai";

const client = new OpenAI({
  baseURL: "http://127.0.0.1:11500/v1",
  apiKey: "local",
  defaultHeaders: { "X-Client-App": "mi-api-node" },
  maxRetries: 3,
});

const stream = await client.chat.completions.create({
  model: "default",
  messages: [{ role: "user", content: "Escribe un haiku sobre Apple Silicon" }],
  stream: true,
});
for await (const chunk of stream) {
  process.stdout.write(chunk.choices[0]?.delta?.content ?? "");
}
```

**Librería `ollama`:**

```js
import { Ollama } from "ollama";

const ollama = new Ollama({ host: "http://127.0.0.1:11500", headers: { "X-Client-App": "mi-api-node" } });
const res = await ollama.chat({ model: "default", messages: [{ role: "user", content: "Hola" }] });
console.log(res.message.content, `${res.eval_count} tokens`);
```

**Vercel AI SDK** (Next.js, Express, etc.):

```js
import { createOpenAICompatible } from "@ai-sdk/openai-compatible";
import { streamText } from "ai";

const localllm = createOpenAICompatible({
  name: "localllm",
  baseURL: "http://127.0.0.1:11500/v1",
  headers: { "X-Client-App": "next-app" },
});

const result = streamText({ model: localllm("default"), prompt: "Dame 3 ideas de nombres" });
for await (const text of result.textStream) process.stdout.write(text);
```

**Sin dependencias (`fetch` + SSE)**: sirve también para Node 18+, Deno, Bun, Cloudflare Workers locales, etc.

```js
export async function* chatStream(messages, { model = "default", signal, app = "fetch-client" } = {}) {
  const res = await fetch("http://127.0.0.1:11500/v1/chat/completions", {
    method: "POST",
    headers: { "Content-Type": "application/json", "X-Client-App": app },
    body: JSON.stringify({ model, messages, stream: true }),
    signal,
  });
  if (res.status === 429 || res.status === 503) {
    const wait = Number(res.headers.get("Retry-After") ?? 2);
    throw Object.assign(new Error(`LocalLLM ocupado, reintenta en ${wait}s`), { retryAfter: wait });
  }
  if (!res.ok) throw new Error(`LocalLLM ${res.status}: ${await res.text()}`);

  const reader = res.body.getReader();
  const decoder = new TextDecoder();
  let buffer = "";
  while (true) {
    const { value, done } = await reader.read();
    if (done) break;
    buffer += decoder.decode(value, { stream: true });
    const lines = buffer.split("\n");
    buffer = lines.pop();                       // línea incompleta para la próxima vuelta
    for (const line of lines) {
      if (!line.startsWith("data: ")) continue;
      const data = line.slice(6).trim();
      if (data === "[DONE]") return;
      const delta = JSON.parse(data).choices?.[0]?.delta?.content;
      if (delta) yield delta;
    }
  }
}

// uso
for await (const t of chatStream([{ role: "user", content: "Hola" }])) process.stdout.write(t);
```

### Electron

Haz las llamadas desde el **proceso main**, porque ahí no aplica CORS. Al renderer pásale el texto por IPC.

```js
// main.js
import { app, BrowserWindow, ipcMain } from "electron";
import OpenAI from "openai";

const llm = new OpenAI({ baseURL: "http://127.0.0.1:11500/v1", apiKey: "local",
                         defaultHeaders: { "X-Client-App": "mi-electron-app", "X-Priority": "high" } });
const controllers = new Map();

ipcMain.handle("llm:chat", async (event, { id, messages }) => {
  const controller = new AbortController();
  controllers.set(id, controller);
  try {
    const stream = await llm.chat.completions.create(
      { model: "default", messages, stream: true }, { signal: controller.signal });
    for await (const chunk of stream) {
      const t = chunk.choices[0]?.delta?.content;
      if (t) event.sender.send(`llm:token:${id}`, t);
    }
  } finally {
    controllers.delete(id);
    event.sender.send(`llm:done:${id}`);
  }
});
ipcMain.on("llm:cancel", (_e, id) => controllers.get(id)?.abort());   // libera el slot en el gateway
```

```js
// preload.js
import { contextBridge, ipcRenderer } from "electron";

contextBridge.exposeInMainWorld("llm", {
  chat(messages, onToken) {
    const id = crypto.randomUUID();
    return new Promise((resolve) => {
      ipcRenderer.on(`llm:token:${id}`, (_e, t) => onToken(t));
      ipcRenderer.once(`llm:done:${id}`, () => { ipcRenderer.removeAllListeners(`llm:token:${id}`); resolve(); });
      ipcRenderer.invoke("llm:chat", { id, messages });
    });
  },
});
```

```js
// renderer (React, Vue o vanilla)
await window.llm.chat([{ role: "user", content: "Hola" }], (t) => (output.textContent += t));
```

El renderer también puede llamar al gateway directamente, porque los orígenes `file://`, `app://` y `http://localhost:*` están permitidos. Aun así, pasar por main evita problemas de CSP y de CORS.

### React / Vue / apps web en el navegador

En el navegador entra en juego CORS. El gateway solo acepta peticiones con `Origin` de la lista `gateway.allowedOrigins` de `config/profiles.json`. Por defecto la lista incluye `http://localhost:*` y `http://127.0.0.1:*`, así que los servidores de desarrollo (Vite, Next.js, CRA) funcionan sin configurar nada.

Si tu web se sirve desde otro dominio, añádelo a esa lista, por ejemplo `"https://intranet.miempresa.com"`, y haz push a este repo. La app lo recarga en caliente en menos de 15 minutos, o al momento con "Sincronizar Git Ahora". No uses `"*"`: dejaría que cualquier web que abras use tu LLM local.

Otra opción es un proxy en el servidor de desarrollo. Con él el navegador ve el mismo origen y no aplica CORS:

```js
// vite.config.js
export default {
  server: { proxy: { "/llm": { target: "http://127.0.0.1:11500", rewrite: (p) => p.replace(/^\/llm/, "") } } },
};
// y en el código usa baseURL "/llm/v1"
```

**React — hook de streaming con cancelación:**

```jsx
import { useCallback, useRef, useState } from "react";

const BASE = "http://127.0.0.1:11500/v1";   // o "/llm/v1" con el proxy de Vite

export function useLocalLLM({ app = "mi-react-app" } = {}) {
  const [text, setText] = useState("");
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState(null);
  const abortRef = useRef(null);

  const send = useCallback(async (messages) => {
    abortRef.current?.abort();
    const controller = new AbortController();
    abortRef.current = controller;
    setText(""); setError(null); setLoading(true);
    try {
      const res = await fetch(`${BASE}/chat/completions`, {
        method: "POST",
        headers: { "Content-Type": "application/json", "X-Client-App": app, "X-Priority": "high" },
        body: JSON.stringify({ model: "default", messages, stream: true }),
        signal: controller.signal,
      });
      if (!res.ok) throw new Error(res.status === 429
        ? `Sin memoria libre, reintenta en ${res.headers.get("Retry-After")}s` : `Error ${res.status}`);
      const reader = res.body.getReader();
      const decoder = new TextDecoder();
      let buffer = "";
      for (;;) {
        const { value, done } = await reader.read();
        if (done) break;
        buffer += decoder.decode(value, { stream: true });
        const lines = buffer.split("\n");
        buffer = lines.pop();
        for (const line of lines) {
          if (!line.startsWith("data: ") || line.includes("[DONE]")) continue;
          const delta = JSON.parse(line.slice(6)).choices?.[0]?.delta?.content;
          if (delta) setText((t) => t + delta);
        }
      }
    } catch (e) {
      if (e.name !== "AbortError") setError(e.message);
    } finally {
      setLoading(false);
    }
  }, [app]);

  const stop = useCallback(() => abortRef.current?.abort(), []);
  return { text, loading, error, send, stop };
}

// uso
export default function Chat() {
  const { text, loading, error, send, stop } = useLocalLLM();
  return (
    <div>
      <button onClick={() => send([{ role: "user", content: "Cuéntame un chiste" }])}>Enviar</button>
      {loading && <button onClick={stop}>Detener</button>}
      {error && <p style={{ color: "red" }}>{error}</p>}
      <pre>{text}</pre>
    </div>
  );
}
```

**Vue 3 — composable:**

```js
// useLocalLLM.js
import { ref } from "vue";

export function useLocalLLM(app = "mi-vue-app") {
  const text = ref(""), loading = ref(false), error = ref(null);
  let controller = null;

  async function send(messages) {
    controller?.abort();
    controller = new AbortController();
    text.value = ""; error.value = null; loading.value = true;
    try {
      const res = await fetch("http://127.0.0.1:11500/v1/chat/completions", {
        method: "POST",
        headers: { "Content-Type": "application/json", "X-Client-App": app },
        body: JSON.stringify({ model: "default", messages, stream: true }),
        signal: controller.signal,
      });
      if (!res.ok) throw new Error(`LocalLLM ${res.status}`);
      const reader = res.body.getReader(), decoder = new TextDecoder();
      let buffer = "";
      for (;;) {
        const { value, done } = await reader.read();
        if (done) break;
        buffer += decoder.decode(value, { stream: true });
        const lines = buffer.split("\n");
        buffer = lines.pop();
        for (const l of lines) {
          if (!l.startsWith("data: ") || l.includes("[DONE]")) continue;
          text.value += JSON.parse(l.slice(6)).choices?.[0]?.delta?.content ?? "";
        }
      }
    } catch (e) {
      if (e.name !== "AbortError") error.value = e.message;
    } finally {
      loading.value = false;
    }
  }
  return { text, loading, error, send, stop: () => controller?.abort() };
}
```

```vue
<script setup>
import { useLocalLLM } from "./useLocalLLM";
const { text, loading, error, send, stop } = useLocalLLM();
</script>

<template>
  <button @click="send([{ role: 'user', content: 'Hola' }])">Enviar</button>
  <button v-if="loading" @click="stop">Detener</button>
  <p v-if="error" class="error">{{ error }}</p>
  <pre>{{ text }}</pre>
</template>
```

Lo mismo vale para Svelte, Angular, Solid o JavaScript sin framework: basta con `fetch` y el mismo parseo de líneas `data:`. También puedes usar el SDK `openai` en el navegador con `dangerouslyAllowBrowser: true`. Ese flag existe para proteger API keys reales; aquí la key es ficticia, así que no expone nada.

### Swift (macOS / iOS Simulator)

```swift
var req = URLRequest(url: URL(string: "http://127.0.0.1:11500/v1/chat/completions")!)
req.httpMethod = "POST"
req.setValue("application/json", forHTTPHeaderField: "Content-Type")
req.setValue("mi-app-swift", forHTTPHeaderField: "X-Client-App")
req.httpBody = try JSONSerialization.data(withJSONObject: [
    "model": "default", "stream": true,
    "messages": [["role": "user", "content": "Hola"]]
])
let (bytes, _) = try await URLSession.shared.bytes(for: req)
for try await line in bytes.lines where line.hasPrefix("data: ") && !line.contains("[DONE]") {
    let obj = try JSONSerialization.jsonObject(with: Data(line.dropFirst(6).utf8)) as? [String: Any]
    let delta = ((obj?["choices"] as? [[String: Any]])?.first?["delta"] as? [String: Any])?["content"] as? String
    print(delta ?? "", terminator: "")
}
```

Una app con sandbox necesita el entitlement `com.apple.security.network.client`.

### IDEs, agentes y herramientas

Cualquier herramienta con opción "OpenAI compatible" o "Ollama" funciona con estos valores:

| Campo | Valor |
|---|---|
| Base URL / API base | `http://127.0.0.1:11500/v1` (OpenAI) o `http://127.0.0.1:11500` (Ollama) |
| API key | `local` |
| Modelo | `default` |

Ejemplo para **Continue** (VS Code / JetBrains), en `~/.continue/config.yaml`:

```yaml
models:
  - name: LocalLLM (M3)
    provider: openai
    model: default
    apiBase: http://127.0.0.1:11500/v1
    apiKey: local
    requestOptions:
      headers:
        X-Client-App: continue
        X-Priority: high
```

Si una herramienta solo permite Ollama en el puerto por defecto, define `OLLAMA_HOST=http://127.0.0.1:11500` antes de lanzarla.

### Ver lo que consume cada app

```bash
curl -s "http://127.0.0.1:11500/v1/metrics?window=24h" | python3 -m json.tool
```

`byClient` agrupa por `X-Client-App`: peticiones, tokens de entrada y salida, tok/s medio y TTFT medio. `recent` muestra las últimas 25 peticiones.

---

## 6. Compilar y empaquetar

Requisitos: macOS 13 o superior en Apple Silicon y Xcode Command Line Tools (`xcode-select --install`).

```bash
swift build -c release            # compilar
.build/release/LocalLLM --headless   # ejecutar sin UI (servidor)
./build_dmg.sh                    # genera dist/LocalLLM-M3.dmg (descarga Ollama oficial)
./scripts/install_app.sh          # lo anterior + reemplaza la app en /Applications
```

```bash
OLLAMA_BIN=/opt/homebrew/bin/ollama ./build_dmg.sh   # Ollama local (sin structured output; ver arriba)
```

```bash
SIGN_IDENTITY="Developer ID Application: Tu Nombre (TEAMID)" NOTARY_PROFILE=perfil ./build_dmg.sh
```

El DMG firmado ad-hoc (por defecto) sirve para tus propios Macs. Para distribuirlo a otros sin el aviso de Gatekeeper hace falta firmar con Developer ID y notarizar (tercera variante).

---

## 7. Notas y límites conocidos

- **Purga de KV-cache**: Ollama no tiene API para vaciar solo el KV-cache. Cuando salta el breaker y no hay generaciones en curso, el gateway descarga el modelo (`keep_alive: 0`), lo que libera pesos y KV. Si hay generaciones activas, la purga espera a que terminen. La siguiente petición vuelve a cargar el modelo (~1–3 s).
- **Breaker con presión normal**: si el kernel informa presión `normal`, el breaker solo se abre por debajo de `normalPressureFloorFraction` × umbral (0.5 por defecto). La memoria del propio modelo durante la generación ya no provoca 429 ni descargas del modelo en cada petición. Con presión `warning`/`critical` se aplica el umbral completo.
- **RAM disponible** = libre + especulativa + purgable + caché de archivos. Es una medida conservadora: no cuenta las páginas anónimas inactivas, que solo se recuperan comprimiendo o paginando a swap.
- **`num_ctx` y `num_gpu`** se inyectan en las rutas nativas. En las rutas `/v1/*` se aplican vía `OLLAMA_CONTEXT_LENGTH` (Ollama ya descarga todas las capas a Metal en Apple Silicon).
- **Ventana de contexto estable**: en las rutas nativas el gateway fija un `num_ctx` por modelo. Una petición que cabe en la ventana cargada la reutiliza (Ollama no recarga el modelo); una mayor la amplía al siguiente múltiplo de `numCtx` (×2, ×4…) con tope `maxCtx` del perfil. Así el Cerebro de Quantlabs puede alternar Tutor (8192) y Constructor de blueprints (12288) sin recargar. `num_thread` se fija a los núcleos de rendimiento si el cliente no lo envía.
- **Nivel 2 (recompilación)** necesita Command Line Tools en el Mac destino. Sin ellas, la configuración se sigue recargando en caliente y el código queda marcado como "pendiente".
- **Puerto**: el gateway usa `11500` y Ollama `11501` para convivir con una instalación de Ollama que ya esté en `11434`. Los modelos se comparten en `~/.ollama/models`.
