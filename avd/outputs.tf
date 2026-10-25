output "resource_group_names" {
  description = "AVD resource group names keyed by environment (shared, prod, test, dr)."
  value       = { for k, v in azurerm_resource_group.this : k => v.name }
}

output "avd_vnet_id" {
  description = "AVD spoke virtual network ID."
  value       = azurerm_virtual_network.avd.id
}

output "avd_subnet_ids" {
  description = "AVD subnet IDs keyed by purpose."
  value       = { for k, v in azurerm_subnet.avd : k => v.id }
}

output "session_host_subnet_id" {
  description = "Subnet ID to place session hosts in."
  value       = azurerm_subnet.avd["session-hosts"].id
}

output "host_pool_ids" {
  description = "Host pool IDs keyed by environment."
  value       = { for k, v in azurerm_virtual_desktop_host_pool.this : k => v.id }
}

output "host_pool_names" {
  description = "Host pool names keyed by environment."
  value       = { for k, v in azurerm_virtual_desktop_host_pool.this : k => v.name }
}

output "workspace_ids" {
  description = "Workspace IDs keyed by environment."
  value       = { for k, v in azurerm_virtual_desktop_workspace.this : k => v.id }
}

output "application_group_ids" {
  description = "Desktop application group IDs keyed by environment."
  value       = { for k, v in azurerm_virtual_desktop_application_group.desktop : k => v.id }
}

output "scaling_plan_ids" {
  description = "Scaling plan IDs keyed by environment."
  value       = { for k, v in azurerm_virtual_desktop_scaling_plan.this : k => v.id }
}

output "compute_gallery_id" {
  description = "Azure Compute Gallery ID."
  value       = azurerm_shared_image_gallery.this.id
}

output "compute_gallery_name" {
  description = "Azure Compute Gallery name."
  value       = azurerm_shared_image_gallery.this.name
}

output "fslogix_storage_account_id" {
  description = "FSLogix storage account ID."
  value       = azurerm_storage_account.fslogix.id
}

output "fslogix_storage_account_name" {
  description = "FSLogix storage account name."
  value       = azurerm_storage_account.fslogix.name
}

output "fslogix_profile_share_paths" {
  description = "UNC paths of the FSLogix profile shares keyed by environment (use as VHDLocations)."
  value = {
    for k, v in azurerm_storage_share.fslogix :
    k => "\\\\${azurerm_storage_account.fslogix.name}.file.core.windows.net\\${v.name}"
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
