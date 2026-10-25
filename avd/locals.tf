locals {
  lz = data.terraform_remote_state.landing_zone.outputs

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

  tags = merge(local.lz.tags, {
    workload = var.workload
    module   = "avd"
  }, var.tags)

  # -------------------------------------------------------------------------
  # Per-environment (prod / test / dr) naming and regions
  # CAF pattern: <resource-type>-<workload>-<environment>-<region>-<instance>
  # -------------------------------------------------------------------------
  env_location = {
    for k, v in var.host_pools :
    k => coalesce(v.location, k == "dr" ? var.dr_location : var.location)
  }

  env_suffix = {
    for k, loc in local.env_location :
    k => "${k}-${lookup(local.region_short_names, loc, loc)}-${var.instance}"
  }

  shared_suffix = "shared-${local.location_short}-${var.instance}"

  resource_groups = merge(
    {
      shared = {
        name        = "rg-${var.workload}-${local.shared_suffix}"
        location    = var.location
        environment = "shared"
      }
    },
    {
      for k, v in var.host_pools : k => {
        name        = "rg-${var.workload}-${local.env_suffix[k]}"
        location    = local.env_location[k]
        environment = k
      }
    }
  )

  host_pool_names       = { for k in keys(var.host_pools) : k => "vdpool-${var.workload}-${local.env_suffix[k]}" }
  workspace_names       = { for k in keys(var.host_pools) : k => "vdws-${var.workload}-${local.env_suffix[k]}" }
  app_group_names       = { for k in keys(var.host_pools) : k => "vdag-${var.workload}-${local.env_suffix[k]}" }
  scaling_plan_names    = { for k in keys(var.host_pools) : k => "vdscaling-${var.workload}-${local.env_suffix[k]}" }
  fslogix_share_names   = { for k in keys(var.host_pools) : k => "profiles-${k}" }
  scaling_plan_env_keys = [for k, v in var.host_pools : k if v.scaling_plan_enabled]

  # -------------------------------------------------------------------------
  # Shared resources
  # -------------------------------------------------------------------------
  vnet_name = "vnet-${var.workload}-${local.shared_suffix}"

  dns_servers = coalesce(var.dns_servers, local.lz.dns_servers)

  subnets = {
    for k, s in var.avd_vnet.subnets : k => {
      name              = "snet-${k}-${var.workload}-${local.shared_suffix}"
      nsg_name          = "nsg-${k}-${var.workload}-${local.shared_suffix}"
      address_prefixes  = s.address_prefixes
      service_endpoints = k == "session-hosts" ? distinct(concat(s.service_endpoints, ["Microsoft.Storage"])) : s.service_endpoints
      associate_nsg     = s.associate_nsg
    }
  }

  nsg_subnets = { for k, s in local.subnets : k => s if s.associate_nsg }

  hub_peering_name = "peer-${local.lz.hub_vnet_name}-to-${local.vnet_name}"
  avd_peering_name = "peer-${local.vnet_name}-to-${local.lz.hub_vnet_name}"

  # Azure Compute Gallery names allow only alphanumerics, underscores and periods.
  compute_gallery_name = "gal_${var.workload}_${replace(local.shared_suffix, "-", "_")}"

  # Storage account names are global, 3-24 lowercase alphanumerics.
  fslogix_storage_account_name = "st${var.workload}fslx${local.location_short}${random_string.storage_suffix.result}"
}
