# 14441-devsecops-templates

Reusable GitHub Actions for the DevSecOps standard (migration from Azure DevOps).

```mermaid
flowchart LR
  PR["PR release/vX.Y.Z → main"] --> ci --> dev --> qa --> prod
  prod -- "required check" --> merge["merge to main"] --> tag["tag vX.Y.Z"]
```

| Piece | What it does |
|---|---|
| [`.github/workflows/deployment.yml`](.github/workflows/deployment.yml) | Master (`workflow_call`): `ci → dev → qa → prod` |
| [`.github/workflows/ci.yml`](.github/workflows/ci.yml) | Version (GitVersion 6), build, test, scan, one artifact |
| [`.github/workflows/deploy.yml`](.github/workflows/deploy.yml) | Deploy to ONE environment (same logic for dev, qa, prod) |
| [`.github/workflows/tag-release.yml`](.github/workflows/tag-release.yml) | Post-merge tag `vX.Y.Z` + GitHub Release |
| [`actions/load-vars`](actions/load-vars/action.yml) | AzDO `variables:` file → `$GITHUB_ENV` |
| [`actions/azure-login`](actions/azure-login/action.yml) | Azure login with OIDC |
| [`examples/consumer/deployment.yml`](examples/consumer/deployment.yml) | The single workflow a consumer repo needs |

Start here: [docs/README.md](docs/README.md) · adopting the template: [docs/consumer-guide.md](docs/consumer-guide.md).
