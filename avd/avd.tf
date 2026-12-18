# ---------------------------------------------------------------------------
# AVD control plane: host pools, desktop application groups, workspaces
# ---------------------------------------------------------------------------

# Preserves existing state after renaming the Terraform resource labels.
moved {
  from = azurerm_virtual_desktop_host_pool.this
  to   = azurerm_virtual_desktop_host_pool.host_pools
}

resource "azurerm_virtual_desktop_host_pool" "host_pools" {
  for_each = var.host_pools

  name                = local.host_pool_names[each.key]
  location            = local.env_location[each.key]
  resource_group_name = azurerm_resource_group.resource_groups[each.key].name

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
  resource_group_name = azurerm_resource_group.resource_groups[each.key].name

  type          = "Desktop"
  host_pool_id  = azurerm_virtual_desktop_host_pool.host_pools[each.key].id
  friendly_name = upper("${var.workload} ${each.key} desktop")
  description   = "${upper(each.key)} desktop application group"

  tags = merge(local.tags, { Environment = local.environment_tag[each.key] })
}

moved {
  from = azurerm_virtual_desktop_workspace.this
  to   = azurerm_virtual_desktop_workspace.workspaces
}

resource "azurerm_virtual_desktop_workspace" "workspaces" {
  for_each = var.host_pools

  name                = local.workspace_names[each.key]
  location            = local.env_location[each.key]
  resource_group_name = azurerm_resource_group.resource_groups[each.key].name

  friendly_name = upper("${var.workload} ${each.key} workspace")
  description   = "${upper(each.key)} Azure Virtual Desktop workspace"

  tags = merge(local.tags, { Environment = local.environment_tag[each.key] })
}

moved {
  from = azurerm_virtual_desktop_workspace_application_group_association.this
  to   = azurerm_virtual_desktop_workspace_application_group_association.workspace_application_associations
}

resource "azurerm_virtual_desktop_workspace_application_group_association" "workspace_application_associations" {
  for_each = var.host_pools

  workspace_id         = azurerm_virtual_desktop_workspace.workspaces[each.key].id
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
