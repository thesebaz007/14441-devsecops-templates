# Runbook: el tren falló

| Síntoma | Causa probable | Arreglo |
|---|---|---|
| Run en rojo con *"workflow file issue"* | La plantilla referenciada (`@main`/`@v1`) no existe o no es accesible | Revisar la ref y Settings → Actions → Access del repo de plantillas |
| `ci`: *GitVersion computed X but the branch says Y* | Nombre de rama o `GitVersion.yml` distinto del estándar | Rama `release/vX.Y.Z` y config estándar |
| `ci`: *Tag vX.Y.Z already exists* | Versión ya liberada | Subir la versión de la rama |
| `ci`: *The release branch moved* | Push nuevo mientras corría | Nada: el run nuevo construye el commit nuevo |
| `load-vars`: *uses '- group: ...'* | Library de AzDO sin migrar | [Migración de libraries](../library-migration.md) |
| `load-vars`: *references $(x)* | Macro entre variables | Escribir el valor literal |
| `deploy`: *sha256 mismatch* | El artefacto no es el que construyó `ci` | No re-ejecutes jobs sueltos de días distintos: relanza el tren |
| `azure-login`: *Missing environment variables* | Falta `AZURE_*` en el Environment | Ver [infra Azure](../infra/azure.md) |
| `azure/login`: *AADSTS700213 / no matching federated identity* | Subject distinto | Debe ser `repo:thesebaz007/<repo>:environment:<env>` |
| PR sin botón de merge | Falta el check `deploy / prod / deploy` o la rama no está al día | Terminar el tren / *Update branch* |
| Run en cola mucho tiempo | Hay otro tren en el grupo `deployment-train` | Esperar o rechazar la aprobación del tren viejo |
