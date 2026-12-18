locals {
  lz = data.terraform_remote_state.landing_zone.outputs

  # Microsoft CAF region abbreviations (https://learn.microsoft.com/azure/cloud-adoption-framework/ready/azure-best-practices/resource-abbreviations)
  region_short_names = {
    uksouth = "uks"
    ukwest  = "ukw"
  }

  location_short = lookup(local.region_short_names, var.location, var.location)

  # CAF environment tag values (DR is upper case). Environment is set per resource;
  # Owner and Criticality are inherited from the landing zone tags.
  environment_tag = {
    prod   = "prod"
    test   = "test"
    dr     = "DR"
    shared = "shared"
  }

  tags = merge(local.lz.tags, {
    Application = "AVD"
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

  # Per-environment RGs (prod/test/dr) hold the AVD control plane; networking,
  # images and FSLogix profiles each get their own shared RG.
  resource_groups = merge(
    {
      network = {
        name        = "rg-${var.workload}-network-${local.shared_suffix}"
        location    = var.location
        environment = "shared"
      }
      images = {
        name        = "rg-${var.workload}-images-${local.shared_suffix}"
        location    = var.location
        environment = "shared"
      }
      profiles = {
        name        = "rg-${var.workload}-profiles-${local.shared_suffix}"
        location    = var.location
        environment = "shared"
      }
      monitoring = {
        name        = "rg-${var.workload}-monitoring-${local.shared_suffix}"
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
  dns_servers = coalesce(var.dns_servers, local.lz.dns_servers)

  # One spoke vnet per environment (prod / test / dr), each peered to the hub.
  vnet_names = { for env in keys(var.avd_vnets) : env => "vnet-${var.workload}-${local.env_suffix[env]}" }

  # Subnets keyed "<env>/<subnet>"
  subnets = merge([
    for env, v in var.avd_vnets : {
      for k, s in v.subnets : "${env}/${k}" => {
        env               = env
        name              = "snet-${k}-${var.workload}-${local.env_suffix[env]}"
        nsg_name          = "nsg-${k}-${var.workload}-${local.env_suffix[env]}"
        address_prefixes  = s.address_prefixes
        service_endpoints = k == "session-hosts" ? distinct(concat(s.service_endpoints, ["Microsoft.Storage"])) : s.service_endpoints
        associate_nsg     = s.associate_nsg
      }
    }
  ]...)

  nsg_subnets = { for k, s in local.subnets : k => s if s.associate_nsg }

  hub_peering_names = { for env, name in local.vnet_names : env => "peer-${local.lz.hub_vnet_name}-to-${name}" }
  avd_peering_names = { for env, name in local.vnet_names : env => "peer-${name}-to-${local.lz.hub_vnet_name}" }

  # Azure Compute Gallery names allow only alphanumerics, underscores and periods.
  compute_gallery_name = "gal_${var.workload}_${replace(local.shared_suffix, "-", "_")}"

  log_analytics_workspace_name = "log-${var.workload}-${local.shared_suffix}"
  data_collection_rule_names   = { for k in keys(var.host_pools) : k => "dcr-${var.workload}-${local.env_suffix[k]}" }

  # Storage account names are global, 3-24 lowercase alphanumerics.
  fslogix_storage_account_names = {
    for k in keys(var.host_pools) :
    k => "st${var.workload}fslx${k}${lookup(local.region_short_names, local.env_location[k], local.env_location[k])}${random_string.storage_suffix.result}"
  }
}
