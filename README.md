# Azure Landing Zone + AVD (Terraform)

## Updating the GitHub repo (git add, commit, push)

Run these from the repo root (`H:\Git_repos\Full-Env`), in order:

1. Check which files changed:

   ```powershell
   git status
   ```

2. Stage the changes (`.` stages everything, or name specific files):

   ```powershell
   git add .
   # or: git add avd/terraform.tfvars README.md
   ```

3. Commit the staged changes with a message:

   ```powershell
   git commit -m "Describe what you changed"
   ```

4. Push the commit to GitHub:

   ```powershell
   git push
   ```

If the push is rejected because GitHub has newer changes, run `git pull` (see below) and then `git push` again.

## Pulling updates from GitHub (git pull)

Use this to download and merge any changes made on GitHub into your local copy:

1. Commit or stash any local changes first (`git status` should be clean).
2. Pull the latest changes:

   ```powershell
   git pull
   ```

3. If Git reports merge conflicts, open the listed files, resolve the conflict markers (`<<<<<<<`, `=======`, `>>>>>>>`), then run `git add <file>` and `git commit` to finish the merge.

Two independently deployable modules using `azurerm ~> 5.11`:

| Folder | Contents |
|---|---|
| `landing-zone/` | Resource groups, hub / management / identity vnets (management and identity peered to the hub), NSGs, Key Vault holding the VM local admin username/password. |
| `avd/` | Separate resource groups for prod, test and DR (host pools, workspaces, desktop app groups, scaling plan), networking (a separate spoke vnet per prod/test/DR peered to the hub, NSGs), images (Azure Compute Gallery) and profiles (a Standard FSLogix storage account and file share per environment, DR in UK West). |

Each folder contains `providers.tf`, `variables.tf`, `locals.tf`, `terraform.tfvars`, `outputs.tf`, `resource-groups.tf`, `networking.tf` and `main.tf` (plus `avd.tf` and `data.tf` in `avd/`).

The AVD module reads the landing zone outputs (hub vnet, DNS servers, Key Vault, tags) through `terraform_remote_state`
(`landing_zone_state_backend` / `landing_zone_state_config`), so **the landing zone must be deployed first**.

## Prerequisites

- Terraform **1.9 or newer** (`terraform version`)
- Azure CLI (`az`)
- Permissions: Owner (or Contributor + User Access Administrator) on the subscription, because role assignments are created; permission to read service principals in Entra ID (for the scaling plan role assignment, or set `scaling_plan_create_role_assignment = false`)

## 1. Configure

```powershell
az login
az account set --subscription "<subscription-id>"
```

Edit `terraform.tfvars` in **both** folders:

- `subscription_id` (same subscription in both)
- Address spaces, regions (`location`, `dr_location`), `workload` and `instance` (used in names)
- `host_pools.*.user_object_ids` (Entra groups allowed to launch each desktop)
- `fslogix_azure_files_authentication` (`AADKERB`, `AD` with an `active_directory` block, or `null`)
- `key_vault_allowed_ip_ranges` if you change `key_vault_network_default_action` to `Deny` (Terraform needs network access to write the secrets)

## 2. Deploy the landing zone

```powershell
cd landing-zone
terraform init
terraform plan -var-file="terraform.tfvars" -out landing-zone.tfplan
terraform apply landing-zone.tfplan
```

The apply pauses about 60 seconds for RBAC propagation before writing the Key Vault secrets.

## 3. Deploy AVD

```powershell
cd ..\avd
terraform init
terraform plan -var-file="terraform.tfvars" -out avd.tfplan
terraform apply avd.tfplan
```

`terraform.tfvars` is loaded automatically, so `-var-file` is optional.

## Using remote state

Uncomment the `backend "azurerm"` block in each `providers.tf`, then update the AVD `terraform.tfvars` to read the landing zone state from the same backend:

```hcl
landing_zone_state_backend = "azurerm"
landing_zone_state_config = {
  resource_group_name  = "rg-tfstate-prod-eus2-001"
  storage_account_name = "sttfstateprodeus2001"
  container_name       = "tfstate"
  key                  = "landing-zone.tfstate"
}
```

## Destroy

Destroy in reverse order:

```powershell
cd avd
terraform destroy
cd ..\landing-zone
terraform destroy
```

Key Vault has purge protection enabled, so its name stays reserved after a destroy. Resource groups use `prevent_deletion_if_contains_resources`, so remove any VMs or other resources you added outside Terraform first.

## Naming convention

CAF pattern: `<type>-<workload>-<environment>-<region>-<instance>`, for example `vnet-hub-prod-eus2-001`, `vdpool-avd-prod-eus2-001`. Storage accounts, the compute gallery and the Key Vault follow the character rules for those resource types (for example `gal_avd_shared_eus2_001`).
