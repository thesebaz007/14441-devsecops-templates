# Deploy on-prem a IIS con un runner self-hosted

El mismo tren (`ci → dev → qa → prod`) puede desplegar un ambiente a IIS en vez de App Service.
CI sigue en `ubuntu-latest`. Solo el job de deploy de ese ambiente corre en un runner Windows dentro de la red.

## Cómo elige el destino

| En el vars-file del ambiente | Destino |
|---|---|
| `webAppName` (+ `resourceGroup`) | Azure App Service, con login OIDC |
| sin `webAppName`, con `iisSiteName` | IIS en el runner que toma el job |

Y en el `deployment.yml` del consumidor, qué runner toma cada ambiente:

```yaml
    with:
      deploy-runs-on: '{"dev":"iis-dev"}'   # dev -> runner con label iis-dev; qa/prod -> runs-on
```

## Qué hace el paso "Deploy to IIS"

Replica la etapa IIS de AzDO, con Windows PowerShell 5.1:

1. Verifica que existan el site (`iisSiteName`) y el app pool (`iisAppPoolName`).
2. Descomprime el paquete. El sha256 ya se verificó (*build once, promote*).
3. Escribe `ASPNETCORE_ENVIRONMENT` en el `web.config`, si el vars-file lo trae.
4. Detiene el pool y respalda `iisPhysicalPath` en `iisBackupFolder\<site>-<fecha>`. Borra los respaldos de más de `iisBackupRetentionDays` días.
5. Copia con `robocopy /MIR` y no toca las carpetas de `iisFoldersToPreserve` (por ejemplo `Logs,Uploads`).
6. Arranca el pool y hace un health check contra `iisSiteUrl`, que debe responder 200 dentro de 1 minuto.
7. Si el health check falla, restaura el respaldo, vuelve a arrancar el pool y el job falla.

## Preparar el servidor (una vez)

En el servidor, como Administrador:

```powershell
irm https://raw.githubusercontent.com/thesebaz007/14441-devsecops-templates/main/scripts/setup-iis-runner.ps1 -OutFile setup-iis-runner.ps1
powershell -ExecutionPolicy Bypass -File .\setup-iis-runner.ps1   # parámetros: -RepoUrl -Label -SiteName -Port ...
```

El script es idempotente. Instala:

- IIS y el **ASP.NET Core Hosting Bundle** (.NET 10; verifica el SHA512).
- **Git for Windows**, **jq** y **yq**. Los pasos comunes del deploy son bash.
- El site y el app pool (*No Managed Code*).
- El **runner** como servicio con `NT AUTHORITY\SYSTEM`, porque tiene que parar pools y escribir en `C:\Sites`. Verifica el SHA256 del zip.

El token de registro lo pide por consola, sin eco. Lo sacas en *repo → Settings → Actions → Runners → New self-hosted runner* y vale 1 hora.

## Operación

- **Si el servidor está apagado**, el job queda en *Queued* hasta 24 h. Enciéndelo y el runner lo toma solo.
- **Rollback:** relanzar el job de un tren anterior, o copiar a mano el último `iisBackupFolder\<site>-<fecha>` (ver [Rollback](rollback.md)).
- **Seguridad:** el runner corre código del repo con permisos de SYSTEM.
  - Regístralo **solo en el repo** que despliega y con un label único.
  - Para repos públicos, el deploy solo corre en PRs `release/*` del mismo repo, y prod sigue con aprobación en el Environment.
  - En la empresa conviene un runner group restringido a esos repos.
