# Guía del consumidor: adoptar la plantilla en menos de 10 minutos

> [!NOTE]
> Requisitos: el repo vive en la org `thesebaz007` y eres admin. La app ya compila con `dotnet` o `npm`.

## 1. Estructura (2 min)

```text
<tu-repo>/
├── .github/
│   ├── workflows/deployment.yml   ← copia de examples/consumer/deployment.yml
│   └── CODEOWNERS
├── devsecops/
│   ├── GitVersion.yml             ← copia exacta del consumidor de referencia
│   └── vars/
│       ├── vars-files-dev.yaml
│       ├── vars-files-qa.yaml
│       └── vars-files-prod.yaml
└── src/                           ← tu app
```

Si vienes de AzDO, `devsecops/` ya existe: **reutiliza los vars-files tal cual** y quita solo los `- group:` y `- template:`
(ver [migración de libraries](library-migration.md)).

## 2. Workflow (1 min)

Copia [`examples/consumer/deployment.yml`](../examples/consumer/deployment.yml) y ajusta solo el bloque `with:`:

```yaml
    with:
      stack: dotnet            # o node
      working-directory: src
      dry-run: true            # false cuando el Environment tenga las variables AZURE_*
```

No uses `secrets: inherit`. Si necesitas un secreto, decláralo explícito en `secrets:`.

## 3. Vars-files (3 min)

Mínimo por stack, en `vars-files-dev.yaml` (CI lee el de dev para compilar):

| .NET | Node |
|---|---|
| `dotnetSdkVersion`, `restoreSolution`, `publishProjects` | `nodeVersion` (y `package-lock.json` en `src/`) |

Por ambiente, el destino: `webAppName` + `resourceGroup` (App Service) o el bloque `iis*` (IIS), y `appUrl`.
Para IIS, ese ambiente se despliega desde un runner self-hosted: `deploy-runs-on` en el `deployment.yml`
(ver [Deploy on-prem a IIS](runbooks/iis-self-hosted.md)).

> [!WARNING]
> Ningún secreto en estos archivos. El parser falla si un nombre parece un secreto (`*Token`, `*Password`...).

## 4. Environments (2 min)

```bash
OWNER=thesebaz007; REPO=<tu-repo>; ME=$(gh api users/<aprobador> --jq .id)
gh api -X PUT repos/$OWNER/$REPO/environments/dev
gh api -X PUT repos/$OWNER/$REPO/environments/qa
gh api -X PUT repos/$OWNER/$REPO/environments/prod --input - <<JSON
{"reviewers":[{"type":"User","id":$ME}],"prevent_self_review":false}
JSON
```

Fase 2 (Azure): en cada Environment, variables `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID`
y la federated credential de ese ambiente (ver [infra Azure](infra/azure.md)).

## 5. Ruleset de `main` (1 min)

```bash
gh api -X POST repos/$OWNER/$REPO/rulesets --input - <<'JSON'
{
  "name": "main: deploy before merge",
  "target": "branch",
  "enforcement": "active",
  "conditions": {"ref_name": {"include": ["~DEFAULT_BRANCH"], "exclude": []}},
  "rules": [
    {"type": "deletion"},
    {"type": "non_fast_forward"},
    {"type": "pull_request", "parameters": {"required_approving_review_count": 0,
      "dismiss_stale_reviews_on_push": false, "require_code_owner_review": false,
      "require_last_push_approval": false, "required_review_thread_resolution": false,
      "allowed_merge_methods": ["merge"]}},
    {"type": "required_status_checks", "parameters": {"strict_required_status_checks_policy": true,
      "required_status_checks": [{"context": "deploy / prod / deploy", "integration_id": 15368}]}}
  ]
}
JSON
```

`15368` es el id de GitHub Actions: así nadie puede "fingir" el check desde otra integración.

## 6. Primera release (1 min)

```bash
git switch -c release/v0.1.0 && git push -u origin release/v0.1.0
gh pr create --base main --title "Release v0.1.0" --body "Primera release"
```

Aprueba prod cuando te llegue la notificación, espera el check verde, mergea (merge commit) y verifica el tag:
`git fetch --tags && git tag -l v0.1.0`.

## Checklist

- [ ] `deployment.yml` copiado, `stack` correcto
- [ ] `devsecops/GitVersion.yml` y los tres vars-files sin `group`/`template`
- [ ] Environments `dev`, `qa`, `prod` (prod con aprobador)
- [ ] Ruleset en `main` con `deploy / prod / deploy`
- [ ] Release `v0.1.0` mergeada y tag creado
