# ADR-0002 · Build once, promote

- **Estado:** aceptada
- **Contexto:** compilar por ambiente produce binarios distintos en qa y prod.
- **Decisión:** `ci` construye un único zip con `version.json`, lo sube como artefacto y publica `artifact-id` + `sha256`. Cada deploy descarga por id y verifica el hash. La configuración por ambiente se lee en runtime.
- **Consecuencias:**
  - ✅ Lo probado en qa es byte a byte lo que llega a prod.
  - ⚠️ Nada específico de ambiente puede hornearse en el build (Next.js: sin `NEXT_PUBLIC_*` por ambiente).
  - ⚠️ Retención de artefactos (30 días) limita el rollback por artefacto; el tag permite reconstruir.
