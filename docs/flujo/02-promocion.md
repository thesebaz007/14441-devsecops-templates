# 02 · Promoción del artefacto (build once, promote)

El artefacto se construye **una sola vez** en `ci`. dev, qa y prod descargan **ese mismo** artefacto.

```mermaid
flowchart LR
  subgraph ci
    B[build + test + scan] --> Z[zip + version.json]
    Z --> H[sha256]
    Z --> U[(upload-artifact<br/>artifact-id)]
  end
  U -->|artifact-id + sha256| dev
  U -->|artifact-id + sha256| qa
  U -->|artifact-id + sha256| prod
  dev --> V1{sha256 ==?}
  qa --> V2{sha256 ==?}
  prod --> V3{sha256 ==?}
```

## Cómo se garantiza

1. `ci` empaqueta la salida (`dotnet publish` o `.next/standalone`) en `drop-<version>.zip`, escribe `version.json`
   dentro y calcula su **sha256**.
2. Lo sube con `actions/upload-artifact`, que devuelve un **artifact-id** inmutable.
3. Cada deploy descarga **por id** (`artifact-ids`, con `digest-mismatch: error`) y recalcula el sha256. Si no coincide, falla.
4. Cada ambiente imprime en el log y en el resumen del job:

```text
PROMOTE env=deploy artifact-id=<id> sha256=<hash>
```

Para comprobar que dev, qa y prod recibieron lo mismo, compara esa línea (o la tabla del *summary*) en los tres jobs.

## Qué NO va en el artefacto

- Valores por ambiente: van en los vars-files (no secretos) o en settings del App Service / Environment (secretos).
- En Next.js nada se "hornea" en el build: la app lee `process.env` en runtime.
- `version.json` es lo único que identifica la build: `/version` (API) y `/api/version` (web) lo exponen.
