# ADR-0001 · Deploy antes del merge

- **Estado:** aceptada
- **Contexto:** en AzDO el merge a `main` no garantizaba que lo mergeado estuviera en prod. Necesitamos que `main` sea la verdad de producción.
- **Decisión:** el PR `release/vX.Y.Z → main` ejecuta `ci → dev → qa → prod`; el deploy a prod es *required check* del ruleset de `main`; el tag se crea después del merge.
- **Consecuencias:**
  - ✅ `main` = prod; el tag apunta al commit desplegado.
  - ✅ Rollback = revert por release.
  - ⚠️ Un tren a la vez y ramas al día: dos releases en paralelo se serializan.
  - ⚠️ Requiere rulesets y aprobadores en Environments (público, o Enterprise en privado).
