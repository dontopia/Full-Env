locals {
  # Microsoft CAF region abbreviations (https://learn.microsoft.com/azure/cloud-adoption-framework/ready/azure-best-practices/resource-abbreviations)
  region_short_names = {
    eastus             = "eus"
    eastus2            = "eus2"
    westus             = "wus"
    westus2            = "wus2"
    westus3            = "wus3"
    centralus          = "cus"
    northcentralus     = "ncus"
    southcentralus     = "scus"
    westcentralus      = "wcus"
    canadacentral      = "cac"
    canadaeast         = "cae"
    northeurope        = "neu"
    westeurope         = "weu"
    uksouth            = "uks"
    ukwest             = "ukw"
    francecentral      = "frc"
    germanywestcentral = "gwc"
    swedencentral      = "sec"
    switzerlandnorth   = "szn"
    australiaeast      = "ae"
    australiasoutheast = "ase"
    southeastasia      = "sea"
    eastasia           = "ea"
    japaneast          = "jpe"
    japanwest          = "jpw"
    centralindia       = "inc"
    southindia         = "ins"
    brazilsouth        = "brs"
  }

  location_short = lookup(local.region_short_names, var.location, var.location)

  # CAF pattern: <resource-type>-<workload/role>-<environment>-<region>-<instance>
  name_suffix = "${var.environment}-${local.location_short}-${var.instance}"

  tags = merge({
    workload    = var.workload
    environment = var.environment
    managed_by  = "terraform"
    module      = "landing-zone"
  }, var.tags)

  # One resource group per network role; the hub lives in 'connectivity'.
  resource_groups = {
    for role in concat(["connectivity"], keys(var.spoke_vnets)) :
    role => "rg-${role}-${local.name_suffix}"
  }

  vnets = merge(
    { hub = merge(var.hub_vnet, { resource_group_key = "connectivity" }) },
    { for k, v in var.spoke_vnets : k => merge(v, { resource_group_key = k }) }
  )

  vnet_names = { for k, v in local.vnets : k => "vnet-${k}-${local.name_suffix}" }

  # Subnets with these names are mandated by Azure and cannot be renamed or have an NSG attached.
  reserved_subnet_names = [
    "GatewaySubnet",
    "AzureFirewallSubnet",
    "AzureFirewallManagementSubnet",
    "AzureBastionSubnet",
    "RouteServerSubnet",
  ]

  subnets = merge([
    for vk, v in local.vnets : {
      for sk, s in v.subnets : "${vk}/${sk}" => {
        vnet_key          = vk
        resource_group    = v.resource_group_key
        name              = contains(local.reserved_subnet_names, sk) ? sk : "snet-${vk}-${sk}-${local.name_suffix}"
        address_prefixes  = s.address_prefixes
        service_endpoints = s.service_endpoints
        associate_nsg     = s.associate_nsg && !contains(local.reserved_subnet_names, sk)
        nsg_name          = "nsg-${vk}-${sk}-${local.name_suffix}"
      }
    }
  ]...)

  nsg_subnets = { for k, s in local.subnets : k => s if s.associate_nsg }

  # Key Vault names are global, 3-24 chars: kv-<workload>-<env>-<region>-<random>
  key_vault_name = "kv-${var.workload}-${var.environment}-${local.location_short}-${random_string.key_vault_suffix.result}"

  key_vault_secret_names = {
    admin_username = "vm-local-admin-username"
    admin_password = "vm-local-admin-password"
  }
}
