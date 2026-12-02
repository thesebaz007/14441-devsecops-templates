# Runbook: aprobar un despliegue a prod

1. Llega la notificación *"Deployment review requested"* (o abre el PR de release → pestaña **Checks** → run de `Deployment`).
2. Antes de aprobar, revisa en el run:
   - `ci`: versión esperada y tests en verde.
   - `dev` y `qa`: el resumen muestra el **mismo `artifact-id` y `sha256`** que `ci`.
   - `qa`: smoke test o validación funcional hechos (la URL está en el Environment).
3. **Review deployments** → marca `prod` → comentario (ticket/cambio) → **Approve and deploy**.
4. Cuando `deploy / prod / deploy` queda verde, mergea el PR con **merge commit**.
5. Verifica el tag: `git fetch --tags && git tag -l 'v*' | tail -1`.

> [!CAUTION]
> **Reject** si el artefacto de qa no es el mismo que se va a promover, o si hay un tren más nuevo para la misma app.
