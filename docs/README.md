# Wiki: estándar DevSecOps en GitHub Actions

Documentación del estándar de CI/CD de la organización `thesebaz007`, migrado desde Azure DevOps.
Vive como *docs-as-code* en este repo: se edita por PR y el portal la renderiza.

> [!NOTE]
> Si vas a adoptar la plantilla en un repo nuevo, empieza por la [guía del consumidor](consumer-guide.md).
> Toma menos de 10 minutos.

## Flujo

| Página | De qué trata |
|---|---|
| [01 · Tren de release](flujo/01-release-train.md) | PR `release/vX.Y.Z` → `ci → dev → qa → prod` → merge → tag |
| [02 · Promoción del artefacto](flujo/02-promocion.md) | *Build once, promote*: cómo se garantiza que prod recibe los mismos bytes |
| [03 · Versionado](flujo/03-versionado.md) | GitVersion 6 y la regla "la versión es el nombre de la rama" |
| [04 · Vars-files de AzDO](flujo/04-vars-files.md) | El parser `load-vars`: formatos, normalización y errores |

## Plataforma

| Página | De qué trata |
|---|---|
| [Guía del consumidor](consumer-guide.md) | Adoptar la plantilla paso a paso |
| [Migración de libraries](library-migration.md) | Variable groups de AzDO → org / repo / environment en GitHub |
| [Infra Azure y OIDC](infra/azure.md) | App Service, Key Vault, federated credentials |

## Runbooks

- [Aprobar un despliegue a prod](runbooks/aprobar-prod.md)
- [Rollback](runbooks/rollback.md)
- [Desplegar una versión ya liberada (portal / IssueOps)](runbooks/deploy-version.md)
- [Hotfix](runbooks/hotfix.md)
- [El tren falló: diagnóstico rápido](runbooks/troubleshooting.md)
- [Deploy on-prem a IIS con runner self-hosted](runbooks/iis-self-hosted.md)

## Decisiones (ADR)

- [ADR-0001 · Deploy antes del merge](adr/0001-deploy-before-merge.md)
- [ADR-0002 · Build once, promote](adr/0002-build-once-promote.md)
- [ADR-0003 · Reutilizar los vars-files de AzDO](adr/0003-vars-files-azdo.md)
- [ADR-0004 · Secretos y libraries](adr/0004-secretos-y-libraries.md)

## Repos del estándar

| Repo | Rol |
|---|---|
| [`14441-devsecops-templates`](https://github.com/thesebaz007/14441-devsecops-templates) | Plantillas (este repo) |
| [`14441-api-consumer-dotnet`](https://github.com/thesebaz007/14441-api-consumer-dotnet) | Consumidor de referencia: API .NET 10 |
| [`14441-front-consumer-nextjs`](https://github.com/thesebaz007/14441-front-consumer-nextjs) | Consumidor de referencia: Next.js (portal de la org) |
