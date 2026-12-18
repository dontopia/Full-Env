data "azurerm_client_config" "current" {}

# ---------------------------------------------------------------------------
# Key Vault: local admin credentials for VM deployments
# ---------------------------------------------------------------------------
resource "random_string" "key_vault_suffix" {
  length  = 4
  lower   = true
  upper   = false
  numeric = true
  special = false
}

resource "random_password" "vm_admin" {
  length           = var.vm_admin_password_length
  special          = true
  override_special = "!#$%&*()-_=+[]{}<>:?"
  min_lower        = 2
  min_upper        = 2
  min_numeric      = 2
  min_special      = 2
}

moved {
  from = azurerm_key_vault.this
  to   = azurerm_key_vault.key_vault
}

resource "azurerm_key_vault" "key_vault" {
  name                = local.key_vault_name
  location            = var.location
  resource_group_name = azurerm_resource_group.resource_groups["management"].name
  tenant_id           = data.azurerm_client_config.current.tenant_id
  sku_name            = var.key_vault_sku

  rbac_authorization_enabled      = true
  purge_protection_enabled        = var.key_vault_purge_protection_enabled
  soft_delete_retention_days      = var.key_vault_soft_delete_retention_days
  public_network_access_enabled   = var.key_vault_public_network_access_enabled
  enabled_for_deployment          = true
  enabled_for_template_deployment = true

  network_acls {
    default_action = var.key_vault_network_default_action
    bypass         = "AzureServices"
    ip_rules       = var.key_vault_allowed_ip_ranges
    virtual_network_subnet_ids = [
      for k, s in azurerm_subnet.subnets : s.id
      if contains(local.subnets[k].service_endpoints, "Microsoft.KeyVault")
    ]
  }

  tags = local.tags

  lifecycle {
    precondition {
      condition     = length(local.key_vault_name) <= 24
      error_message = "The generated Key Vault name '${local.key_vault_name}' exceeds 24 characters. Shorten 'workload' or use a region listed in local.region_short_names."
    }
  }
}

# The deploying identity needs data-plane access to write the secrets.
resource "azurerm_role_assignment" "deployer_key_vault_administrator" {
  scope                = azurerm_key_vault.key_vault.id
  role_definition_name = "Key Vault Administrator"
  principal_id         = data.azurerm_client_config.current.object_id
}

resource "azurerm_role_assignment" "secrets_user" {
  for_each = toset(var.key_vault_secrets_user_principal_ids)

  scope                = azurerm_key_vault.key_vault.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = each.value
}

# RBAC assignments can take a while to propagate before secrets can be written.
resource "time_sleep" "rbac_propagation" {
  create_duration = "60s"

  depends_on = [azurerm_role_assignment.deployer_key_vault_administrator]
}

resource "azurerm_key_vault_secret" "vm_admin_username" {
  name         = local.key_vault_secret_names.admin_username
  value        = var.vm_admin_username
  key_vault_id = azurerm_key_vault.key_vault.id
  content_type = "text/plain"
  tags         = local.tags

  depends_on = [time_sleep.rbac_propagation]
}

resource "azurerm_key_vault_secret" "vm_admin_password" {
  name         = local.key_vault_secret_names.admin_password
  value        = random_password.vm_admin.result
  key_vault_id = azurerm_key_vault.key_vault.id
  content_type = "text/plain"
  tags         = local.tags

  depends_on = [time_sleep.rbac_propagation]
}
