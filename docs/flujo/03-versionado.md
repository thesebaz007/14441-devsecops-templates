# 03 · Versionado

**La versión es el nombre de la rama**: `release/v1.4.0` → `1.4.0`. GitVersion 6 la calcula y `ci` valida que coincidan.

| Paso | Detalle |
|---|---|
| Herramienta | GitVersion **6.8.x** con `gittools/actions/gitversion/{setup,execute}@v4.7.2` (v5 es para GitVersion 7) |
| Config | `devsecops/GitVersion.yml` en cada consumidor |
| Checkout | `fetch-depth: 0` y `ref: <rama de release>` |
| Validación | `SemVer == MajorMinorPatch == versión de la rama`, y que el tag `vX.Y.Z` no exista |

```yaml
# devsecops/GitVersion.yml
workflow: GitHubFlow/v1
tag-prefix: '[vV]?'
branches:
  release:
    regex: ^releases?[\/-]v?(?<BranchName>.+)$
    label: ''
    increment: None
    is-release-branch: true
    mode: ContinuousDeployment   # sin sufijo -N: SemVer = 1.4.0
    prevent-increment:
      when-current-commit-tagged: true
    source-branches: [main]
  main:
    increment: Patch
    label: ''
```

> [!TIP]
> Si `ci` falla con *"GitVersion computed X but the branch says Y"*, revisa que la rama se llame exactamente
> `release/vX.Y.Z` y que `devsecops/GitVersion.yml` sea el del estándar.

Después del merge, `tag-release` crea el tag anotado `vX.Y.Z` sobre el merge commit y una GitHub Release con notas generadas.
