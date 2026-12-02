# Runbook: rollback

`main` es lo que está en prod y cada release tiene su tag y su artefacto. Hay dos caminos:

## A. Revertir con una release nueva (recomendado)

1. `git switch -c release/vX.Y.(Z+1) main`
2. `git revert -m 1 <merge commit de la release mala>`
3. PR a `main` → el tren completo despliega la versión corregida. Queda trazado.

## B. Re-desplegar el artefacto anterior (emergencia)

Los artefactos viven 30 días. Desde el run de la release buena:

```bash
gh run download <run-id-de-la-release-buena> --repo thesebaz007/<repo> --dir ./rollback
az webapp deploy --resource-group rg-14441-devsecops --name app-14441-<app>-prod \
  --src-path ./rollback/drop-<version>.zip --type zip
```

Después abre igual la release de revert (camino A) para que `main` vuelva a ser lo que está en prod.

> [!NOTE]
> En IIS on-prem el orquestador de AzDO guardaba un backup (`iisBackupFolder`, `iisBackupRetentionDays`).
> Al migrar el deploy IIS a un runner self-hosted, se conserva esa lógica en el paso de deploy.
