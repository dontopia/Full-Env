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

  # Performance counters and event logs AVD Insights reads from session hosts.
  insights_perf_counters = {
    30 = [
      "\\LogicalDisk(C:)\\Avg. Disk Queue Length",
      "\\LogicalDisk(C:)\\Current Disk Queue Length",
      "\\Memory\\Available Mbytes",
      "\\Memory\\Page Faults/sec",
      "\\Memory\\Pages/sec",
      "\\Memory\\% Committed Bytes In Use",
      "\\PhysicalDisk(*)\\Avg. Disk Queue Length",
      "\\PhysicalDisk(*)\\Avg. Disk sec/Read",
      "\\PhysicalDisk(*)\\Avg. Disk sec/Transfer",
      "\\PhysicalDisk(*)\\Avg. Disk sec/Write",
      "\\Processor Information(_Total)\\% Processor Time",
      "\\User Input Delay per Process(*)\\Max Input Delay",
      "\\User Input Delay per Session(*)\\Max Input Delay",
      "\\RemoteFX Network(*)\\Current TCP RTT",
      "\\RemoteFX Network(*)\\Current UDP Bandwidth",
    ]
    60 = [
      "\\Terminal Services(*)\\Active Sessions",
      "\\Terminal Services(*)\\Inactive Sessions",
      "\\Terminal Services(*)\\Total Sessions",
    ]
  }

  insights_event_logs = [
    "Application!*[System[(Level=2 or Level=3)]]",
    "System!*[System[(Level=2 or Level=3)]]",
    "Microsoft-Windows-TerminalServices-RemoteConnectionManager/Admin!*[System[(Level=2 or Level=3 or Level=4 or Level=0)]]",
    "Microsoft-Windows-TerminalServices-LocalSessionManager/Operational!*[System[(Level=2 or Level=3 or Level=4 or Level=0)]]",
    "Microsoft-FSLogix-Apps/Operational!*[System[(Level=2 or Level=3 or Level=4 or Level=0)]]",
    "Microsoft-FSLogix-Apps/Admin!*[System[(Level=2 or Level=3 or Level=4 or Level=0)]]",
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

# Associate with session host VMs (azurerm_monitor_data_collection_rule_association) when they are deployed.
resource "azurerm_monitor_data_collection_rule" "insights" {
  for_each = toset(local.insights_env_keys)

  name                = local.data_collection_rule_names[each.key]
  location            = local.env_location[each.key]
  resource_group_name = azurerm_resource_group.resource_groups["monitoring"].name
  kind                = "Windows"
  description         = "AVD Insights data collection for the ${each.key} host pool"
  tags                = merge(local.tags, { Environment = local.environment_tag[each.key] })

  destinations {
    log_analytics {
      name                  = "law-avd-insights"
      workspace_resource_id = azurerm_log_analytics_workspace.log_analytics_workspace.id
    }
  }

  data_sources {
    dynamic "performance_counter" {
      for_each = local.insights_perf_counters
      content {
        name                          = "perf-${performance_counter.key}s"
        streams                       = ["Microsoft-Perf"]
        sampling_frequency_in_seconds = tonumber(performance_counter.key)
        counter_specifiers            = performance_counter.value
      }
    }

    windows_event_log {
      name           = "events-avd"
      streams        = ["Microsoft-Event"]
      x_path_queries = local.insights_event_logs
    }
  }

  data_flow {
    streams      = ["Microsoft-Perf", "Microsoft-Event"]
    destinations = ["law-avd-insights"]
  }
}
