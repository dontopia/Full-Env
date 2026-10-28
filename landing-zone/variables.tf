variable "subscription_id" {
  description = "ID of the subscription the landing zone is deployed into."
  type        = string
}

variable "workload" {
  description = "Short workload/organisation name used in resource names (max 6 chars, lowercase alphanumeric)."
  type        = string
  default     = "lz"

  validation {
    condition     = can(regex("^[a-z0-9]{2,6}$", var.workload))
    error_message = "workload must be 2-6 lowercase alphanumeric characters."
  }
}

variable "environment" {
  description = "Environment short name used in resource names."
  type        = string
  default     = "prod"

  validation {
    condition     = contains(["prod", "test", "dev", "dr", "shared"], var.environment)
    error_message = "environment must be one of: prod, test, dev, dr, shared."
  }
}

variable "location" {
  description = "Azure region for all landing zone resources."
  type        = string
  default     = "uksouth"
}

variable "instance" {
  description = "Instance number appended to resource names."
  type        = string
  default     = "001"
}

variable "tags" {
  description = "Tags applied to every resource."
  type        = map(string)
  default     = {}
}

variable "dns_servers" {
  description = "Custom DNS servers (for example the domain controllers in the identity vnet) applied to all vnets. Empty uses Azure-provided DNS."
  type        = list(string)
  default     = []
}

variable "hub_vnet" {
  description = "Hub virtual network. Subnets are keyed by purpose; reserved names (GatewaySubnet, AzureFirewallSubnet, AzureBastionSubnet) are used as-is."
  type = object({
    address_space = list(string)
    subnets = map(object({
      address_prefixes  = list(string)
      associate_nsg     = optional(bool, true)
      service_endpoints = optional(list(string), [])
    }))
  })
}

variable "spoke_vnets" {
  description = "Spoke virtual networks peered to the hub, keyed by role. Must contain 'management' and 'identity'."
  type = map(object({
    address_space = list(string)
    subnets = map(object({
      address_prefixes  = list(string)
      associate_nsg     = optional(bool, true)
      service_endpoints = optional(list(string), [])
    }))
  }))

  validation {
    condition     = contains(keys(var.spoke_vnets), "management") && contains(keys(var.spoke_vnets), "identity")
    error_message = "spoke_vnets must contain the keys 'management' and 'identity'."
  }
}

variable "hub_allow_gateway_transit" {
  description = "Allow spokes to use the hub's VPN/ExpressRoute gateway. Enable only once a gateway exists in the hub."
  type        = bool
  default     = false
}

variable "spoke_use_remote_gateways" {
  description = "Spokes use the hub's gateway. Requires hub_allow_gateway_transit and an existing hub gateway."
  type        = bool
  default     = false
}

variable "vm_admin_username" {
  description = "Local administrator username stored in Key Vault for VM deployments."
  type        = string
  default     = "vmadmin"
}

variable "vm_admin_password_length" {
  description = "Length of the generated local administrator password."
  type        = number
  default     = 24

  validation {
    condition     = var.vm_admin_password_length >= 14 && var.vm_admin_password_length <= 123
    error_message = "Password length must be between 14 and 123."
  }
}

variable "key_vault_sku" {
  description = "Key Vault SKU (standard or premium)."
  type        = string
  default     = "standard"
}

variable "key_vault_soft_delete_retention_days" {
  description = "Days soft-deleted Key Vault items are retained (7-90)."
  type        = number
  default     = 90
}

variable "key_vault_purge_protection_enabled" {
  description = "Enable purge protection on the Key Vault."
  type        = bool
  default     = true
}

variable "key_vault_public_network_access_enabled" {
  description = "Allow public network access to the Key Vault (restricted by the network ACL below)."
  type        = bool
  default     = true
}

variable "key_vault_network_default_action" {
  description = "Default network ACL action for the Key Vault (Allow or Deny)."
  type        = string
  default     = "Deny"

  validation {
    condition     = contains(["Allow", "Deny"], var.key_vault_network_default_action)
    error_message = "key_vault_network_default_action must be Allow or Deny."
  }
}

variable "key_vault_allowed_ip_ranges" {
  description = "Public IPs/CIDRs allowed through the Key Vault firewall. Include the address Terraform runs from when the default action is Deny."
  type        = list(string)
  default     = []
}

variable "key_vault_secrets_user_principal_ids" {
  description = "Object IDs granted 'Key Vault Secrets User' (read secrets), for example the identities that deploy session host VMs."
  type        = list(string)
  default     = []
}
