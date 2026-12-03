# Migración de libraries (variable groups) de AzDO a GitHub

En AzDO, cada pipeline enlaza una o más *libraries*: unas compartidas por más de 30 repos (Sonar, Veracode, JFrog,
URLs de plataforma) y otras propias de cada app y ambiente (`<id>-<app>-<env>`, el `appVarGroup` de los vars-files).
GitHub no tiene variable groups; tiene tres niveles con precedencia **environment > repo > org**.

```mermaid
flowchart TB
  subgraph AzDO
    L1["Library compartida<br/>(30+ repos)"]
    L2["Library compartida<br/>por ambiente"]
    L3["Library individual<br/>&lt;id&gt;-&lt;app&gt;-&lt;env&gt;"]
    VF["vars-files (no secretos)"]
  end
  subgraph GitHub
    OV["Org variables / secrets<br/>visibilidad: selected"]
    KV["Azure Key Vault<br/>(secretos de prod, vía OIDC)"]
    EV["Environment variables / secrets<br/>dev · qa · prod"]
    RV["Repo variables / secrets"]
    F["devsecops/vars (igual)"]
  end
  L1 -->|no secreto| OV
  L1 -->|secreto| OV
  L1 -.->|a mediano plazo| KV
  L2 -->|sufijo _DEV/_QA/_PROD| OV
  L3 -->|cambia por ambiente| EV
  L3 -->|igual en todos| RV
  VF --> F
```

## Tabla de decisión

| En AzDO | En GitHub | Notas |
|---|---|---|
| Compartida, no secreta (URL de Sonar, JFrog, Veracode) | **Org variable**, visibilidad `selected` | Prefijo por herramienta: `SONAR_HOST_URL`, `JFROG_URL` |
| Compartida, secreta (tokens) | **Org secret** `selected`; prod en **Key Vault** | Los secretos de AzDO no se exportan: hay que recargarlos |
| Compartida y distinta por ambiente | Org var/secret con sufijo `_DEV`/`_QA`/`_PROD` | La plantilla resuelve `vars[format('X_{0}', env)]` |
| Individual, igual en todos los ambientes | **Repo variable / secret** | |
| Individual, distinta por ambiente (`<id>-<app>-<env>`) | **Environment variable / secret** | Los de prod se liberan solo tras la aprobación |
| Valores no secretos que ya están en vars-files | Se quedan en `devsecops/vars/` | Sin cambios |
| Service connections (Sonar, Veracode, Artifactory, Azure) | Org secrets/vars u **OIDC** (Azure, JFrog) | Sin credenciales de larga vida donde se pueda |

> [!IMPORTANT]
> En **repos privados** las org variables/secrets y los environments con aprobadores requieren plan **Team/Enterprise**
> (aprobadores en privados: solo Enterprise). En la org de prueba los repos son públicos por eso.

## Límites a tener en cuenta

| Nivel | Secrets | Variables |
|---|---|---|
| Organización | 1.000 | 1.000 |
| Repositorio | 100 | 500 |
| Environment | 100 | 100 |

## Procedimiento

1. **Inventario** (sin valores): `az pipelines variable-group list --org <url> --project <p> -o json` → nombre, variables,
   cuáles son `isSecret`, y qué pipelines las usan.
2. **Clasificar** cada grupo con la tabla de arriba. Un grupo usado por 30+ repos → org; `<id>-<app>-<env>` → environment.
3. **Generar comandos** (no secretos se copian; secretos se piden aparte):

```bash
# Compartida, no secreta, a los repos que la usan
gh variable set SONAR_HOST_URL --org thesebaz007 --visibility selected \
  --repos 14441-api-consumer-dotnet,14441-front-consumer-nextjs --body "https://sonar.example.com"
# Compartida, secreta
gh secret set SONAR_TOKEN --org thesebaz007 --visibility selected --repos <lista>
# Individual por ambiente
gh variable set FEATURE_X --repo thesebaz007/<repo> --env qa --body "on"
gh secret set DB_PASSWORD --repo thesebaz007/<repo> --env prod
```

4. **Quitar** los `- group:` de los vars-files (el parser falla mientras existan) y borrar `appVarGroup` si se quiere
   (hoy se ignora con un warning).
5. **Validar** con un tren completo en `release/*`.

## Convenciones de nombres

- MAYÚSCULAS con `_`, prefijo por dominio: `SONAR_`, `VERACODE_`, `JFROG_`, `AZURE_`, `APP_`.
- Sufijo de ambiente solo en org-level: `SONAR_TOKEN_PROD`.
- Un dueño por grupo de org variables (CODEOWNERS del repo de plantillas documenta quién).
