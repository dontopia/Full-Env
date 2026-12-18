# ---------------------------------------------------------------------------
# Log Analytics workspace and AVD Insights diagnostics
# ---------------------------------------------------------------------------
resource "azurerm_log_analytics_workspace" "log_analytics_workspace" {
  name                = local.log_analytics_workspace_name
  location            = var.location
  resource_group_name = azurerm_resource_group.resource_groups["monitoring"].name
  sku                 = "PerGB2018"
  retention_in_days   = var.log_analytics_retention_in_days
  tags                = merge(local.tags, { Environment = local.environment_tag["shared"] })
}

locals {
  # AVD Insights is enabled only for the production host pool.
  insights_env_keys = ["prod"]

  # Log categories AVD Insights reads from the host pool.
  host_pool_log_categories = [
    "Checkpoint",
    "Error",
    "Management",
    "Connection",
    "HostRegistration",
    "AgentHealthStatus",
  ]
}

resource "azurerm_monitor_diagnostic_setting" "host_pool_insights" {
  for_each = toset(local.insights_env_keys)

  name                       = "diag-${local.host_pool_names[each.key]}"
  target_resource_id         = azurerm_virtual_desktop_host_pool.host_pools[each.key].id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.log_analytics_workspace.id

  dynamic "enabled_log" {
    for_each = toset(local.host_pool_log_categories)
    content {
      category = enabled_log.value
    }
  }
}
