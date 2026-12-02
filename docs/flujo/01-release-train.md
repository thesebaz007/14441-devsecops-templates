# 01 · Tren de release

El estándar es **PR-driven y deploy-before-merge**: el PR de release despliega a todos los ambientes
y solo se puede mergear cuando prod terminó bien. Por eso **`main` es siempre lo que está en producción**.

```mermaid
sequenceDiagram
  autonumber
  actor Dev as Desarrollador
  participant GH as GitHub (PR)
  participant CI as ci
  participant D as dev
  participant Q as qa
  participant P as prod
  actor Ap as Aprobador
  Dev->>GH: push release/v1.4.0 + PR a main
  GH->>CI: Deployment (pull_request)
  CI->>CI: GitVersion = 1.4.0 ✔, build, test, scan, artefacto
  CI->>D: mismo artefacto (id + sha256)
  D->>Q: mismo artefacto
  Q->>P: espera aprobación del Environment prod
  Ap-->>P: Approve
  P-->>GH: check "deploy / prod / deploy" ✔
  Dev->>GH: Merge (ruleset lo permite)
  GH->>GH: push a main → job tag → v1.4.0 + Release
```

## Piezas

| Dónde | Qué |
|---|---|
| Consumidor `.github/workflows/deployment.yml` | Único workflow. Job `deploy` en PR `release/*`; job `tag` en push a `main` |
| Plantilla `deployment.yml` | Maestra: jobs `ci`, `dev`, `qa`, `prod` |
| Plantilla `ci.yml` | Versión, build, test, escaneo, artefacto |
| Plantilla `deploy.yml` | Un ambiente; `environment: <env>` aplica sus reglas |
| Plantilla `tag-release.yml` | Tag `vX.Y.Z` y GitHub Release |
| Ruleset de `main` | PR obligatorio, rama al día, check `deploy / prod / deploy` |

## Reglas

- Solo las ramas `release/vX.Y.Z` disparan el tren. Un PR `feature/*` corre el workflow pero el job `deploy` se salta,
  así que **nunca aparece el check de prod y el PR no se puede mergear**. Las features van a una rama de release.
- **Un tren a la vez**: todos los PRs de release comparten el grupo de concurrencia `deployment-train`
  (`cancel-in-progress: false`). El segundo tren espera a que termine el primero.
- GitHub guarda **un solo run pendiente** por grupo: si llega un tercero, el pendiente anterior se cancela (el que corre, no).
- **Rama al día**: al mergear una release, las demás deben actualizarse desde `main` y recorrer el tren de nuevo.
  Es intencional: prod nunca recibe algo que no incluya lo que ya está en prod.
- Un push nuevo a la rama de release dispara un tren nuevo, que queda en espera hasta que el actual termine.
  Para no esperar la aprobación del tren viejo, recházalo en la pantalla de aprobación o cancela ese run.

> [!IMPORTANT]
> El tag se calcula del PR que generó el merge. Usa **merge commit** (no squash ni rebase) para que el tag quede sobre
> el commit exacto que pasó por prod.

## Nombre del required check

```
deploy / prod / deploy
```

`deploy` (job del consumidor) / `prod` (job de la maestra) / `deploy` (job de `deploy.yml`).
