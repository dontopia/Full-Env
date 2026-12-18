# ---------------------------------------------------------------------------
# Scaling plan for the prod host pool(s)
# ---------------------------------------------------------------------------
moved {
  from = azurerm_virtual_desktop_scaling_plan.this
  to   = azurerm_virtual_desktop_scaling_plan.scaling_plans
}

resource "azurerm_virtual_desktop_scaling_plan" "scaling_plans" {
  for_each = toset(local.scaling_plan_env_keys)

  name                = local.scaling_plan_names[each.key]
  location            = local.env_location[each.key]
  resource_group_name = azurerm_resource_group.resource_groups[each.key].name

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
    hostpool_id          = azurerm_virtual_desktop_host_pool.host_pools[each.key].id
    scaling_plan_enabled = true
  }

  tags = merge(local.tags, { Environment = local.environment_tag[each.key] })

  depends_on = [azurerm_role_assignment.scaling_plan_power_management]
}

# Allows the AVD service to start/stop session host VMs in the scaled environment's resource group.
resource "azurerm_role_assignment" "scaling_plan_power_management" {
  for_each = var.scaling_plan_create_role_assignment ? toset(local.scaling_plan_env_keys) : toset([])

  scope                = azurerm_resource_group.resource_groups[each.key].id
  role_definition_name = "Desktop Virtualization Power On Off Contributor"
  principal_id         = data.azuread_service_principal.avd[0].object_id
}
