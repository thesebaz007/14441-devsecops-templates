# Infra Azure y OIDC

Fase 2 del estándar: deploy real a **Azure App Service** con login **OIDC** (sin credenciales guardadas en GitHub).
La infra vive en Terraform (`14441-infra-azure`).

```mermaid
flowchart LR
  subgraph GitHub
    J["job deploy<br/>environment: qa"] -->|"id-token (OIDC)<br/>sub=repo:org/repo:environment:qa"| E
  end
  subgraph Entra ID
    E["App registration<br/>federated credential por env"]
  end
  E -->|token| ARM[Azure Resource Manager]
  J -->|zip deploy| W["App Service<br/>app-14441-&lt;app&gt;-qa"]
  W -->|managed identity| KV[(Key Vault<br/>secretos)]
```

## Recursos (rg-14441-devsecops, East US 2)

| Recurso | Nombre | SKU / costo |
|---|---|---|
| App Service Plan Linux | `asp-14441-devsecops` | **F1 (gratis)** |
| Web apps API (.NET 10) | `app-14441-api-{dev,qa,prod}` | incluidas en F1 |
| Web apps web (Node 22) | `app-14441-web-{dev,qa,prod}` | incluidas en F1 |
| Key Vault (RBAC) | `kv-14441-devsecops` | Standard, centavos al mes |

> [!WARNING]
> Límites de **F1**: sin slots (no hay swap), sin Always On (el primer request tras inactividad es lento),
> 60 min de CPU/día por app, 1 GB de RAM. Sirve para validar el flujo; para producción real usa B1/P0v3 o superior.

## Secretos

- Nunca en vars-files ni en el repo. Los secretos de las apps van a **Key Vault** y el App Service los lee con
  **Key Vault references** (`@Microsoft.KeyVault(SecretUri=...)`) usando su managed identity (rol *Key Vault Secrets User*).
- GitHub solo guarda **variables** no secretas en cada Environment: `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID`.

## Identidad para GitHub (la crea un admin del tenant)

Una app registration con **una federated credential por repo y ambiente**. Subject:
`repo:thesebaz007/<repo>:environment:<env>`.

```bash
APP_ID=$(az ad app create --display-name gh-14441-deployer --query appId -o tsv)
az ad sp create --id "$APP_ID"
for repo in 14441-api-consumer-dotnet 14441-front-consumer-nextjs; do
  for env in dev qa prod; do
    az ad app federated-credential create --id "$APP_ID" --parameters "{
      \"name\": \"${repo}-${env}\",
      \"issuer\": \"https://token.actions.githubusercontent.com\",
      \"subject\": \"repo:thesebaz007/${repo}:environment:${env}\",
      \"audiences\": [\"api://AzureADTokenExchange\"]
    }"
  done
done
# Mínimo privilegio: Website Contributor solo sobre el resource group
az role assignment create --assignee "$APP_ID" --role "Website Contributor" \
  --scope "/subscriptions/<SUBSCRIPTION_ID>/resourceGroups/rg-14441-devsecops"
```

Después, en cada Environment de cada consumidor:

```bash
for repo in 14441-api-consumer-dotnet 14441-front-consumer-nextjs; do
  for env in dev qa prod; do
    gh variable set AZURE_CLIENT_ID       --repo thesebaz007/$repo --env $env --body "$APP_ID"
    gh variable set AZURE_TENANT_ID       --repo thesebaz007/$repo --env $env --body "<TENANT_ID>"
    gh variable set AZURE_SUBSCRIPTION_ID --repo thesebaz007/$repo --env $env --body "<SUBSCRIPTION_ID>"
  done
done
```

Y en el `deployment.yml` del consumidor: `dry-run: false`.

> [!TIP]
> Para separar prod del resto, crea dos app registrations (no-prod y prod) y da a la de prod acceso solo a las apps `*-prod`.
