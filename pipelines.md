# Deploying with GitHub Actions

Step by step guide to deploy `landing-zone/` and then `avd/` from GitHub Actions, authenticating to Azure with OpenID Connect (no stored client secrets) and keeping Terraform state in an Azure Storage account.

Order of deployment is always **landing-zone first, then avd**, because the AVD module reads the landing zone outputs through `terraform_remote_state`.

## 1. Create the remote state storage

GitHub runners are ephemeral, so local state cannot be used. Create a storage account for state once (run locally):

```powershell
az login
az account set --subscription "<subscription-id>"

$rg   = "rg-tfstate-prod-uks-001"
$sa   = "sttfstateprodlzuks001"   # globally unique, 3-24 lowercase alphanumerics
az group create --name $rg --location uksouth
az storage account create --name $sa --resource-group $rg --location uksouth --sku Standard_GRS --allow-blob-public-access false --min-tls-version TLS1_2
az storage container create --name tfstate --account-name $sa --auth-mode login
```

## 2. Create the identity GitHub will use

Create an app registration with a service principal:

```powershell
$app = az ad app create --display-name "github-full-env-terraform" | ConvertFrom-Json
az ad sp create --id $app.appId
$app.appId        # this is AZURE_CLIENT_ID
az account show --query tenantId -o tsv   # AZURE_TENANT_ID
```

Grant it the permissions Terraform needs:

```powershell
$sub = az account show --query id -o tsv

# Create resources and role assignments (the AVD scaling plan and desktop users need role assignments).
az role assignment create --assignee $app.appId --role "Owner" --scope "/subscriptions/$sub"

# Read/write the state blobs using Entra ID auth.
az role assignment create --assignee $app.appId --role "Storage Blob Data Contributor" `
  --scope "/subscriptions/$sub/resourceGroups/$rg/providers/Microsoft.Storage/storageAccounts/$sa"
```

The AVD module looks up the Azure Virtual Desktop service principal with the `azuread` provider. Either:

- grant the app the Microsoft Graph application permission **Application.Read.All** and give admin consent, or
- set `scaling_plan_create_role_assignment = false` in `avd/terraform.tfvars` and create that role assignment manually.

## 3. Add federated credentials (OIDC)

Replace `<org>/<repo>` with your GitHub repository. One credential is needed for pull requests (plan) and one for the `production` environment (apply):

```powershell
$appObjectId = $app.id

@'
{ "name": "github-pr", "issuer": "https://token.actions.githubusercontent.com",
  "subject": "repo:<org>/<repo>:pull_request", "audiences": ["api://AzureADTokenExchange"] }
'@ | Set-Content pr.json
az ad app federated-credential create --id $appObjectId --parameters pr.json

@'
{ "name": "github-production", "issuer": "https://token.actions.githubusercontent.com",
  "subject": "repo:<org>/<repo>:environment:production", "audiences": ["api://AzureADTokenExchange"] }
'@ | Set-Content prod.json
az ad app federated-credential create --id $appObjectId --parameters prod.json

Remove-Item pr.json, prod.json
```

## 4. Configure the repository

In GitHub go to **Settings > Secrets and variables > Actions** and add these repository secrets:

| Secret | Value |
|---|---|
| `AZURE_CLIENT_ID` | App registration (client) ID from step 2 |
| `AZURE_TENANT_ID` | Entra tenant ID |
| `AZURE_SUBSCRIPTION_ID` | Subscription ID |
| `TFSTATE_RESOURCE_GROUP` | `rg-tfstate-prod-uks-001` |
| `TFSTATE_STORAGE_ACCOUNT` | `sttfstateprodlzuks001` |

Then go to **Settings > Environments**, create an environment called `production`, and add **Required reviewers**. The apply jobs pause here until someone approves.

Optionally protect `main` (**Settings > Branches**) so changes must go through a pull request.

## 5. Switch the Terraform code to the remote backend

1. In [landing-zone/providers.tf](landing-zone/providers.tf) replace the commented backend with an empty block (the pipeline supplies the values):

   ```hcl
   backend "azurerm" {
     use_azuread_auth = true
   }
   ```

2. Do the same in [avd/providers.tf](avd/providers.tf).

3. In [avd/terraform.tfvars](avd/terraform.tfvars) point the AVD module at the landing zone state in Azure Storage:

   ```hcl
   landing_zone_state_backend = "azurerm"
   landing_zone_state_config = {
     resource_group_name  = "rg-tfstate-prod-uks-001"
     storage_account_name = "sttfstateprodlzuks001"
     container_name       = "tfstate"
     key                  = "landing-zone.tfstate"
     use_azuread_auth     = "true"
   }
   ```

4. The `subscription_id` in each `terraform.tfvars` is a placeholder. The pipeline overrides it with `TF_VAR_subscription_id`, so it does not need to be edited.

5. Commit `.terraform.lock.hcl` in both folders (generate it with `terraform init`) so runners use the same provider versions.

## 6. Add the workflow

Create `.github/workflows/terraform.yml`:

```yaml
name: terraform

on:
  pull_request:
    paths: ["landing-zone/**", "avd/**"]
  push:
    branches: [main]
    paths: ["landing-zone/**", "avd/**"]
  workflow_dispatch:

permissions:
  id-token: write   # OIDC token for Azure login
  contents: read
  pull-requests: write

env:
  ARM_USE_OIDC: "true"
  ARM_CLIENT_ID: ${{ secrets.AZURE_CLIENT_ID }}
  ARM_TENANT_ID: ${{ secrets.AZURE_TENANT_ID }}
  ARM_SUBSCRIPTION_ID: ${{ secrets.AZURE_SUBSCRIPTION_ID }}
  TF_VAR_subscription_id: ${{ secrets.AZURE_SUBSCRIPTION_ID }}
  TF_IN_AUTOMATION: "true"

jobs:
  landing-zone-plan:
    runs-on: ubuntu-latest
    defaults:
      run:
        working-directory: landing-zone
    steps:
      - uses: actions/checkout@v4
      - uses: hashicorp/setup-terraform@v3
        with:
          terraform_version: "~> 1.9"
      - run: terraform fmt -check -recursive
      - run: >
          terraform init
          -backend-config="resource_group_name=${{ secrets.TFSTATE_RESOURCE_GROUP }}"
          -backend-config="storage_account_name=${{ secrets.TFSTATE_STORAGE_ACCOUNT }}"
          -backend-config="container_name=tfstate"
          -backend-config="key=landing-zone.tfstate"
      - run: terraform validate
      - run: terraform plan -input=false -out=tfplan

  landing-zone-apply:
    if: github.ref == 'refs/heads/main' && github.event_name != 'pull_request'
    needs: landing-zone-plan
    runs-on: ubuntu-latest
    environment: production   # requires reviewer approval
    defaults:
      run:
        working-directory: landing-zone
    steps:
      - uses: actions/checkout@v4
      - uses: hashicorp/setup-terraform@v3
        with:
          terraform_version: "~> 1.9"
      - run: >
          terraform init
          -backend-config="resource_group_name=${{ secrets.TFSTATE_RESOURCE_GROUP }}"
          -backend-config="storage_account_name=${{ secrets.TFSTATE_STORAGE_ACCOUNT }}"
          -backend-config="container_name=tfstate"
          -backend-config="key=landing-zone.tfstate"
      - run: terraform apply -input=false -auto-approve

  avd-plan:
    needs: landing-zone-plan
    runs-on: ubuntu-latest
    defaults:
      run:
        working-directory: avd
    steps:
      - uses: actions/checkout@v4
      - uses: hashicorp/setup-terraform@v3
        with:
          terraform_version: "~> 1.9"
      - run: terraform fmt -check -recursive
      - run: >
          terraform init
          -backend-config="resource_group_name=${{ secrets.TFSTATE_RESOURCE_GROUP }}"
          -backend-config="storage_account_name=${{ secrets.TFSTATE_STORAGE_ACCOUNT }}"
          -backend-config="container_name=tfstate"
          -backend-config="key=avd.tfstate"
      - run: terraform validate
      - run: terraform plan -input=false -out=tfplan

  avd-apply:
    if: github.ref == 'refs/heads/main' && github.event_name != 'pull_request'
    needs: [avd-plan, landing-zone-apply]   # landing zone must be applied first
    runs-on: ubuntu-latest
    environment: production
    defaults:
      run:
        working-directory: avd
    steps:
      - uses: actions/checkout@v4
      - uses: hashicorp/setup-terraform@v3
        with:
          terraform_version: "~> 1.9"
      - run: >
          terraform init
          -backend-config="resource_group_name=${{ secrets.TFSTATE_RESOURCE_GROUP }}"
          -backend-config="storage_account_name=${{ secrets.TFSTATE_STORAGE_ACCOUNT }}"
          -backend-config="container_name=tfstate"
          -backend-config="key=avd.tfstate"
      - run: terraform apply -input=false -auto-approve
```

How it behaves:

- **Pull request:** runs `fmt`, `validate` and `plan` for both modules. Nothing is changed in Azure.
- **Merge to `main`:** plans again, then waits for approval in the `production` environment, applies the landing zone, and only then plans/applies AVD.
- **Manual run:** `workflow_dispatch` lets you rerun from the **Actions** tab.

## 7. Run it

1. Push the changes from steps 5 and 6 to a branch and open a pull request.
2. Review the plan output in the **Actions** run.
3. Merge the pull request.
4. When the apply job pauses, open the run in **Actions** and click **Review deployments > production > Approve**.
5. After the landing zone apply finishes, the AVD jobs run automatically.

## Notes

- The first plan for `avd` on a pull request fails until the landing zone has been applied once, because `terraform_remote_state` has no state to read. Apply `landing-zone` first (merge, or run it manually), then re-run the pull request checks.
- Use the Key Vault created by the landing zone for the VM admin credentials. Nothing sensitive is stored in the repository or in GitHub secrets besides the IDs listed above.
- `key_vault_network_default_action` set to `Deny` blocks GitHub-hosted runners from writing secrets. Keep it `Allow`, use a self-hosted runner inside the network, or add the runner IP range to `key_vault_allowed_ip_ranges`.
- To destroy the environment, run `terraform destroy` locally or add a separate manually triggered workflow. Destroy `avd` before `landing-zone`.
