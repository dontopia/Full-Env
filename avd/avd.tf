# ---------------------------------------------------------------------------
# AVD control plane: host pools, desktop application groups, workspaces
# ---------------------------------------------------------------------------

# Preserves existing state after the rename from "this" to "HostPools".
moved {
  from = azurerm_virtual_desktop_host_pool.this
  to   = azurerm_virtual_desktop_host_pool.HostPools
}

resource "azurerm_virtual_desktop_host_pool" "HostPools" {
  for_each = var.host_pools

  name                = local.host_pool_names[each.key]
  location            = local.env_location[each.key]
  resource_group_name = azurerm_resource_group.this[each.key].name

  friendly_name = coalesce(each.value.friendly_name, upper("${var.workload} ${each.key} host pool"))
  description   = coalesce(each.value.description, "${upper(each.key)} Azure Virtual Desktop host pool")

  type                             = each.value.type
  load_balancer_type               = each.value.type == "Personal" ? "Persistent" : each.value.load_balancer_type
  maximum_sessions_allowed         = each.value.type == "Pooled" ? each.value.maximum_sessions_allowed : null
  personal_desktop_assignment_type = each.value.type == "Personal" ? coalesce(each.value.personal_desktop_assignment_type, "Automatic") : null
  preferred_app_group_type         = "Desktop"
  start_vm_on_connect              = each.value.start_vm_on_connect
  validate_environment             = each.value.validate_environment
  custom_rdp_properties            = each.value.custom_rdp_properties
  public_network_access            = each.value.public_network_access

  tags = merge(local.tags, { Environment = local.environment_tag[each.key] })
}

resource "azurerm_virtual_desktop_application_group" "desktop" {
  for_each = var.host_pools

  name                = local.app_group_names[each.key]
  location            = local.env_location[each.key]
  resource_group_name = azurerm_resource_group.this[each.key].name

  type          = "Desktop"
  host_pool_id  = azurerm_virtual_desktop_host_pool.HostPools[each.key].id
  friendly_name = upper("${var.workload} ${each.key} desktop")
  description   = "${upper(each.key)} desktop application group"

  tags = merge(local.tags, { Environment = local.environment_tag[each.key] })
}

resource "azurerm_virtual_desktop_workspace" "this" {
  for_each = var.host_pools

  name                = local.workspace_names[each.key]
  location            = local.env_location[each.key]
  resource_group_name = azurerm_resource_group.this[each.key].name

  friendly_name = upper("${var.workload} ${each.key} workspace")
  description   = "${upper(each.key)} Azure Virtual Desktop workspace"

  tags = merge(local.tags, { Environment = local.environment_tag[each.key] })
}

resource "azurerm_virtual_desktop_workspace_application_group_association" "this" {
  for_each = var.host_pools

  workspace_id         = azurerm_virtual_desktop_workspace.this[each.key].id
  application_group_id = azurerm_virtual_desktop_application_group.desktop[each.key].id
}

# Users/groups allowed to open the desktop.
resource "azurerm_role_assignment" "desktop_users" {
  for_each = merge([
    for env, hp in var.host_pools : {
      for oid in hp.user_object_ids : "${env}/${oid}" => { env = env, object_id = oid }
    }
  ]...)

  scope                = azurerm_virtual_desktop_application_group.desktop[each.value.env].id
  role_definition_name = "Desktop Virtualization User"
  principal_id         = each.value.object_id
}

# ---------------------------------------------------------------------------
# Scaling plan for the prod host pool(s)
# ---------------------------------------------------------------------------
resource "azurerm_virtual_desktop_scaling_plan" "this" {
  for_each = toset(local.scaling_plan_env_keys)

  name                = local.scaling_plan_names[each.key]
  location            = local.env_location[each.key]
  resource_group_name = azurerm_resource_group.this[each.key].name

  friendly_name = upper("${var.workload} ${each.key} scaling plan")
  description   = "${upper(each.key)} host pool scaling plan"
  time_zone     = var.scaling_plan.time_zone
  exclusion_tag = var.scaling_plan.exclusion_tag

  dynamic "schedule" {
    for_each = var.scaling_plan.schedules
    content {
      name                                 = schedule.value.name
      days_of_week                         = schedule.value.days_of_week
      ramp_up_start_time                   = schedule.value.ramp_up_start_time
      ramp_up_load_balancing_algorithm     = schedule.value.ramp_up_load_balancing_algorithm
      ramp_up_minimum_hosts_percent        = schedule.value.ramp_up_minimum_hosts_percent
      ramp_up_capacity_threshold_percent   = schedule.value.ramp_up_capacity_threshold_percent
      peak_start_time                      = schedule.value.peak_start_time
      peak_load_balancing_algorithm        = schedule.value.peak_load_balancing_algorithm
      ramp_down_start_time                 = schedule.value.ramp_down_start_time
      ramp_down_load_balancing_algorithm   = schedule.value.ramp_down_load_balancing_algorithm
      ramp_down_minimum_hosts_percent      = schedule.value.ramp_down_minimum_hosts_percent
      ramp_down_capacity_threshold_percent = schedule.value.ramp_down_capacity_threshold_percent
      ramp_down_force_logoff_users         = schedule.value.ramp_down_force_logoff_users
      ramp_down_wait_time_minutes          = schedule.value.ramp_down_wait_time_minutes
      ramp_down_notification_message       = schedule.value.ramp_down_notification_message
      ramp_down_stop_hosts_when            = schedule.value.ramp_down_stop_hosts_when
      off_peak_start_time                  = schedule.value.off_peak_start_time
      off_peak_load_balancing_algorithm    = schedule.value.off_peak_load_balancing_algorithm
    }
  }

  host_pool {
    hostpool_id          = azurerm_virtual_desktop_host_pool.HostPools[each.key].id
    scaling_plan_enabled = true
  }

  tags = merge(local.tags, { Environment = local.environment_tag[each.key] })

  depends_on = [azurerm_role_assignment.scaling_plan_power_management]
}

# Allows the AVD service to start/stop session host VMs in the scaled environment's resource group.
resource "azurerm_role_assignment" "scaling_plan_power_management" {
  for_each = var.scaling_plan_create_role_assignment ? toset(local.scaling_plan_env_keys) : toset([])

  scope                = azurerm_resource_group.this[each.key].id
  role_definition_name = "Desktop Virtualization Power On Off Contributor"
  principal_id         = data.azuread_service_principal.avd[0].object_id
}
