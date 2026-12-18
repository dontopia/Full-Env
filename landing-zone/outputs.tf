output "resource_group_names" {
  description = "Resource group names keyed by network role."
  value       = { for k, v in azurerm_resource_group.resource_groups : k => v.name }
}

output "location" {
  description = "Azure region of the landing zone."
  value       = var.location
}

output "location_short" {
  description = "CAF region abbreviation used in names."
  value       = local.location_short
}

output "environment" {
  description = "Landing zone environment name."
  value       = var.environment
}

output "hub_vnet_id" {
  description = "Hub virtual network ID."
  value       = azurerm_virtual_network.virtual_networks["hub"].id
}

output "hub_vnet_name" {
  description = "Hub virtual network name."
  value       = azurerm_virtual_network.virtual_networks["hub"].name
}

output "hub_resource_group_name" {
  description = "Resource group containing the hub virtual network."
  value       = azurerm_resource_group.resource_groups["connectivity"].name
}

output "hub_allow_gateway_transit" {
  description = "Whether the hub allows gateway transit; AVD peering mirrors this."
  value       = var.hub_allow_gateway_transit
}

output "vnet_ids" {
  description = "IDs of all landing zone virtual networks keyed by role."
  value       = { for k, v in azurerm_virtual_network.virtual_networks : k => v.id }
}

output "subnet_ids" {
  description = "Subnet IDs keyed by '<vnet role>/<subnet purpose>'."
  value       = { for k, v in azurerm_subnet.subnets : k => v.id }
}

output "dns_servers" {
  description = "Custom DNS servers configured on the landing zone vnets."
  value       = var.dns_servers
}

output "key_vault_id" {
  description = "Key Vault ID."
  value       = azurerm_key_vault.key_vault.id
}

output "key_vault_name" {
  description = "Key Vault name."
  value       = azurerm_key_vault.key_vault.name
}

output "key_vault_uri" {
  description = "Key Vault URI."
  value       = azurerm_key_vault.key_vault.vault_uri
}

output "vm_admin_username_secret_id" {
  description = "Versionless Key Vault secret ID of the local admin username."
  value       = azurerm_key_vault_secret.vm_admin_username.versionless_id
}

output "vm_admin_password_secret_id" {
  description = "Versionless Key Vault secret ID of the local admin password."
  value       = azurerm_key_vault_secret.vm_admin_password.versionless_id
}

output "vm_admin_password_secret_name" {
  description = "Name of the local admin password secret."
  value       = azurerm_key_vault_secret.vm_admin_password.name
}

output "tags" {
  description = "Base tags applied by the landing zone."
  value       = local.tags
}
