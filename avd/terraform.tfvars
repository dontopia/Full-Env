subscription_id = "00000000-0000-0000-0000-000000000000" # replace with your subscription ID

workload    = "avd"
location    = "uksouth"
dr_location = "ukwest"
instance    = "001"

# Extra tags merged with the CAF tags (Environment, Owner, Criticality, Application) set in locals.tf.
tags = {}

# Where to read the landing-zone outputs from (local state by default).
landing_zone_state_backend = "local"
landing_zone_state_config = {
  path = "../landing-zone/terraform.tfstate"
}

# Null inherits the DNS servers configured in the landing zone.
dns_servers = null

# Main address space: 10.15.0.0/16 (see landing-zone/terraform.tfvars). The AVD vnets use the /20 blocks
# 10.15.48.0/20 (prod), 10.15.64.0/20 (test) and 10.15.80.0/20 (dr).
avd_vnets = {
  prod = {
    address_space = ["10.15.48.0/20"]
    subnets = {
      session-hosts = {
        address_prefixes = ["10.15.48.0/22"]
      }
      private-endpoints = {
        address_prefixes = ["10.15.52.0/24"]
      }
    }
  }
  test = {
    address_space = ["10.15.64.0/20"]
    subnets = {
      session-hosts = {
        address_prefixes = ["10.15.64.0/22"]
      }
      private-endpoints = {
        address_prefixes = ["10.15.68.0/24"]
      }
    }
  }
  dr = {
    address_space = ["10.15.80.0/20"]
    subnets = {
      session-hosts = {
        address_prefixes = ["10.15.80.0/22"]
      }
      private-endpoints = {
        address_prefixes = ["10.15.84.0/24"]
      }
    }
  }
}

spoke_use_remote_gateways = false

host_pools = {
  prod = {
    friendly_name            = "AVD Production"
    type                     = "Pooled"
    load_balancer_type       = "BreadthFirst"
    maximum_sessions_allowed = 10
    start_vm_on_connect      = true
    scaling_plan_enabled     = true
    user_object_ids          = [] # Entra groups allowed to launch the prod desktop
  }
  test = {
    friendly_name            = "AVD Test"
    type                     = "Pooled"
    load_balancer_type       = "DepthFirst"
    maximum_sessions_allowed = 5
    validate_environment     = true
    user_object_ids          = []
  }
  dr = {
    friendly_name            = "AVD Disaster Recovery"
    type                     = "Pooled"
    load_balancer_type       = "BreadthFirst"
    maximum_sessions_allowed = 10
    fslogix_replication_type = "LRS" # UK West has no availability zones, so ZRS is unavailable
    user_object_ids          = []
  }
}

scaling_plan = {
  time_zone     = "Eastern Standard Time"
  exclusion_tag = "excludeFromScaling"
  schedules = [
    {
      name                 = "weekdays"
      days_of_week         = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday"]
      ramp_up_start_time   = "06:00"
      peak_start_time      = "08:00"
      ramp_down_start_time = "18:00"
      off_peak_start_time  = "20:00"
    },
    {
      name                            = "weekends"
      days_of_week                    = ["Saturday", "Sunday"]
      ramp_up_start_time              = "08:00"
      ramp_up_minimum_hosts_percent   = 10
      peak_start_time                 = "10:00"
      ramp_down_start_time            = "16:00"
      ramp_down_minimum_hosts_percent = 0
      off_peak_start_time             = "18:00"
    },
  ]
}

scaling_plan_create_role_assignment = true

compute_gallery_description = "Azure Virtual Desktop session host images"

log_analytics_retention_in_days = 30

fslogix_storage_replication_type = "LRS"
fslogix_share_quota_gb           = 200
fslogix_share_access_tier        = "TransactionOptimized"
fslogix_network_default_action   = "Deny"
fslogix_allowed_ip_ranges        = []

# Identity-based auth for Azure Files. Entra Kerberos shown; use "AD" with an
# active_directory block for AD DS-joined session hosts, or null to skip.
fslogix_azure_files_authentication = {
  directory_type = "AADKERB"
}
