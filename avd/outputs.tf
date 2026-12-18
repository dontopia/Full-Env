output "resource_group_names" {
  description = "AVD resource group names keyed by purpose (prod, test, dr, network, images, profiles)."
  value       = { for k, v in azurerm_resource_group.resource_groups : k => v.name }
}

output "avd_vnet_ids" {
  description = "AVD spoke virtual network IDs keyed by environment."
  value       = { for k, v in azurerm_virtual_network.avd : k => v.id }
}

output "avd_subnet_ids" {
  description = "AVD subnet IDs keyed by <environment>/<subnet>."
  value       = { for k, v in azurerm_subnet.avd : k => v.id }
}

output "session_host_subnet_ids" {
  description = "Subnet IDs to place session hosts in, keyed by environment."
  value       = { for env in keys(var.avd_vnets) : env => azurerm_subnet.avd["${env}/session-hosts"].id }
}

output "host_pool_ids" {
  description = "Host pool IDs keyed by environment."
  value       = { for k, v in azurerm_virtual_desktop_host_pool.host_pools : k => v.id }
}

output "host_pool_names" {
  description = "Host pool names keyed by environment."
  value       = { for k, v in azurerm_virtual_desktop_host_pool.host_pools : k => v.name }
}

output "workspace_ids" {
  description = "Workspace IDs keyed by environment."
  value       = { for k, v in azurerm_virtual_desktop_workspace.workspaces : k => v.id }
}

output "application_group_ids" {
  description = "Desktop application group IDs keyed by environment."
  value       = { for k, v in azurerm_virtual_desktop_application_group.desktop : k => v.id }
}

output "scaling_plan_ids" {
  description = "Scaling plan IDs keyed by environment."
  value       = { for k, v in azurerm_virtual_desktop_scaling_plan.scaling_plans : k => v.id }
}

output "compute_gallery_id" {
  description = "Azure Compute Gallery ID."
  value       = azurerm_shared_image_gallery.shared_image_gallery.id
}

output "compute_gallery_name" {
  description = "Azure Compute Gallery name."
  value       = azurerm_shared_image_gallery.shared_image_gallery.name
}

output "log_analytics_workspace_id" {
  description = "Log Analytics workspace ID."
  value       = azurerm_log_analytics_workspace.log_analytics_workspace.id
}

output "log_analytics_workspace_name" {
  description = "Log Analytics workspace name."
  value       = azurerm_log_analytics_workspace.log_analytics_workspace.name
}

output "data_collection_rule_ids" {
  description = "AVD Insights data collection rule IDs keyed by environment (associate with session host VMs)."
  value       = { for k, v in azurerm_monitor_data_collection_rule.insights : k => v.id }
}

output "fslogix_storage_account_ids" {
  description = "FSLogix storage account IDs keyed by environment."
  value       = { for k, v in azurerm_storage_account.fslogix : k => v.id }
}

output "fslogix_storage_account_names" {
  description = "FSLogix storage account names keyed by environment."
  value       = { for k, v in azurerm_storage_account.fslogix : k => v.name }
}

output "fslogix_profile_share_paths" {
  description = "UNC paths of the FSLogix profile shares keyed by environment (use as VHDLocations)."
  value = {
    for k, v in azurerm_storage_share.fslogix :
    k => "\\\\${azurerm_storage_account.fslogix[k].name}.file.core.windows.net\\${v.name}"
  }
}

# Passed through from the landing zone for session host deployments.
output "key_vault_id" {
  description = "Landing zone Key Vault holding the local admin credentials."
  value       = local.lz.key_vault_id
}

output "vm_admin_username_secret_id" {
  description = "Landing zone Key Vault secret ID of the session host local admin username."
  value       = local.lz.vm_admin_username_secret_id
}

output "vm_admin_password_secret_id" {
  description = "Landing zone Key Vault secret ID of the session host local admin password."
  value       = local.lz.vm_admin_password_secret_id
}
