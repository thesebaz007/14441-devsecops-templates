# ADR-0004 · Secretos y libraries

- **Estado:** propuesta
- **Contexto:** AzDO usa variable groups compartidos (30+ repos) e individuales; GitHub no tiene equivalente directo.
- **Decisión:** compartidos → org variables/secrets con visibilidad `selected`; individuales por ambiente → Environment variables/secrets; secretos de runtime de las apps → Key Vault con Key Vault references; Azure → OIDC sin secretos. Detalle en [migración de libraries](../library-migration.md).
- **Consecuencias:**
  - ✅ Secretos de prod solo se liberan tras la aprobación del Environment.
  - ✅ Sin credenciales de larga vida para Azure.
  - ⚠️ Los secretos de AzDO no se pueden exportar: hay que recargarlos.
