# Desplegar una versión ya liberada

El tren (`release/vX.Y.Z → main`) sigue siendo el único camino para **liberar** código.
Este flujo **re-despliega** una versión que ya pasó el tren en un ambiente: un rollback a la
versión anterior, refrescar `dev` o `qa`, o volver a desplegar prod después de un incidente.

## De dónde sale el paquete

1. El tren construye el zip una vez (`ci`) y lo despliega a dev, qa y prod.
2. Después del merge, `tag-release.yml` crea el tag `vX.Y.Z` y su Release, y `release-assets.yml` le
   **adjunta ese mismo zip** y su `.sha256`, bajados del run del tren. No recompila.
3. `deploy-release.yml` baja el zip del Release, verifica el sha256 y que `version.json` coincida con el tag, y llama al
   mismo `deploy.yml` del tren. Aplican las reglas del Environment (prod con aprobación), IIS o
   App Service según el vars-file, health check y restore.

Los vars-files se leen **del tag**, no de `main`: se despliega la versión con su configuración de ese momento.

> [!IMPORTANT]
> Solo se pueden re-desplegar las versiones tagueadas con el job `assets` (abajo).
> Los Releases anteriores no tienen zip; para esos usa el camino B de [Rollback](rollback.md).

## Desde el portal (IssueOps)

1. **Pipelines** muestra, por app, la versión que tiene cada ambiente y los últimos runs.
2. Con **Desplegar** se abre la operación *Desplegar versión* con la app y el ambiente ya elegidos.
   Escribe el tag (`vX.Y.Z`) y envía.
3. Se crea un issue en el repo del portal. En qa y prod alguien de `platform-approvers`
   comenta `/approve`.
4. El workflow `issueops` dispara `deploy-version.yml` en el repo de la app y cierra el issue con el enlace.
5. En prod, el job además espera la aprobación del Environment, igual que en el tren.

## A mano

```bash
gh workflow run deploy-version.yml --repo thesebaz007/<repo> -f environment=qa -f version=v0.2.0
```

O en GitHub: *Actions → deploy-version → Run workflow*.

## En el consumidor

```yaml
# .github/workflows/deploy-version.yml
on:
  workflow_dispatch:
    inputs:
      environment: { type: choice, options: [dev, qa, prod], required: true }
      version: { type: string, required: true }
jobs:
  deploy:
    permissions: { contents: read, id-token: write }
    uses: thesebaz007/14441-devsecops-templates/.github/workflows/deploy-release.yml@main
    with:
      version: ${{ inputs.version }}
      environment: ${{ inputs.environment }}
      stack: dotnet
      dry-run: false
      deploy-runs-on: '{"dev":"iis-dev"}'   # el mismo valor que en deployment.yml
```

Y en `deployment.yml`, después del job `tag`:

```yaml
  assets:
    needs: tag
    if: needs.tag.outputs.tag != ''
    permissions: { contents: write, actions: read }   # actions: read = encontrar el run del tren y bajar su paquete
    uses: thesebaz007/14441-devsecops-templates/.github/workflows/release-assets.yml@main
    with:
      tag: ${{ needs.tag.outputs.tag }}
```

`release-assets` va aparte de `tag-release` porque pide `actions: read`. Un consumidor que todavía no
da ese permiso sigue tagueando igual.

`deploy-version.yml` usa el mismo grupo de concurrencia que el tren, así un re-despliegue nunca se cruza
con una release en curso.
