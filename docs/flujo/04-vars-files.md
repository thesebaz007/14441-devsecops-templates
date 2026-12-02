# 04 · Vars-files de AzDO (`actions/load-vars`)

Los consumidores siguen usando los mismos archivos de AzDO (`devsecops/vars/vars-files-<env>.yaml`).
El composite `load-vars` los lee con `yq` y los exporta a `$GITHUB_ENV`.

## Formatos aceptados

```yaml
# Mapa (el más común)
variables:
  dotnetSdkVersion: '10.0.x'
  app.name: 'sample-api'
```

```yaml
# Lista name/value
variables:
  - name: dotnetSdkVersion
    value: '10.0.x'
```

## Normalización (igual que AzDO)

MAYÚSCULAS, y `.` y espacios pasan a `_`. El camelCase **no** se separa:

| En el archivo | En el job |
|---|---|
| `app.name` | `APP_NAME` |
| `dotnetSdkVersion` | `DOTNETSDKVERSION` |
| `ASPNETCORE_ENVIRONMENT` | `ASPNETCORE_ENVIRONMENT` |

## Lo que falla de inmediato (`::error`)

| Encuentra | Por qué | Qué hacer |
|---|---|---|
| `- group: <library>` | No hay variable groups en GitHub | Ver [migración de libraries](../library-migration.md) |
| `- template: ...` | No hay templates de variables | Copiar los valores al archivo |
| `${{ ... }}` o `$[ ... ]` | Expresiones de AzDO | Resolver el valor |
| `$(otraVar)` | Macros entre variables | Escribir el valor literal |
| Nombres tipo `*Token`, `*Password`, `*Secret` | Los secretos nunca van en vars-files | Environment secret / Key Vault |
| Nombres que pisan `GITHUB_*`, `RUNNER_*`, `PATH`... | Romperían el runner | Renombrar |

## Lo que se traduce o se ignora

- **Predefinidas de AzDO** se traducen: `$(System.DefaultWorkingDirectory)`, `$(Build.SourcesDirectory)`,
  `$(Pipeline.Workspace)` → `$GITHUB_WORKSPACE`; `$(Build.ArtifactStagingDirectory)` → `$RUNNER_TEMP/staging`;
  `$(Agent.TempDirectory)` → `$RUNNER_TEMP`.
- `appVarGroup` se ignora con `::warning`: su papel lo cumple el **GitHub Environment**.
- `*ServiceConnection` se exporta pero avisa: en GitHub son org secrets/vars u OIDC.

## Variables que la plantilla usa

| Variable | Usada por | Default |
|---|---|---|
| `dotnetSdkVersion` / `nodeVersion` | ci | `10.0.x` / `22` |
| `buildConfiguration`, `restoreSolution`, `publishProjects` | ci (.NET) | `Release`, —, obligatorio |
| `skipUnitTests`, `testResultsDir` | ci | `false`, `$RUNNER_TEMP/TestResults` |
| `pipelineArtifactName` | ci | `drop` |
| `webAppName`, `resourceGroup`, `webAppSlot` | deploy (App Service) | — |
| `iisSiteName`, `iisAppPoolName`, `iisPhysicalPath`, `iisBackup*` | deploy (plan IIS) | — |
| `appUrl` / `iisSiteUrl` | URL del Environment | — |

El resto se exporta igual, para pasos propios del consumidor.
