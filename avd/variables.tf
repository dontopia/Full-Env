variable "subscription_id" {
  description = "ID of the subscription AVD is deployed into (must be the same subscription as the landing zone hub, or have access to its hub resource group)."
  type        = string
}

variable "workload" {
  description = "Workload name used in resource names."
  type        = string
  default     = "avd"

  validation {
    condition     = can(regex("^[a-z0-9]{2,6}$", var.workload))
    error_message = "workload must be 2-6 lowercase alphanumeric characters."
  }
}

variable "location" {
  description = "Primary Azure region (prod, test, shared resources and the AVD vnet)."
  type        = string
  default     = "uksouth"
}

variable "dr_location" {
  description = "Azure region for DR resources."
  type        = string
  default     = "ukwest"
}

variable "instance" {
  description = "Instance number appended to resource names."
  type        = string
  default     = "001"
}

variable "tags" {
  description = "Tags applied to every resource (merged with the landing zone tags)."
  type        = map(string)
  default     = {}
}

# ---------------------------------------------------------------------------
# Landing zone integration
# ---------------------------------------------------------------------------
variable "landing_zone_state_backend" {
  description = "Backend type holding the landing-zone state (local, azurerm, ...)."
  type        = string
  default     = "local"
}

variable "landing_zone_state_config" {
  description = "Backend configuration used to read the landing-zone state."
  type        = map(string)
  default = {
    path = "../landing-zone/terraform.tfstate"
  }
}

variable "dns_servers" {
  description = "Custom DNS servers for the AVD vnet. Null inherits the landing zone's dns_servers output."
  type        = list(string)
  default     = null
}

# ---------------------------------------------------------------------------
# Networking
# ---------------------------------------------------------------------------
variable "avd_vnets" {
  description = "AVD spoke virtual networks keyed by environment (prod, test, dr), each peered to the landing zone hub. Address spaces must not overlap. Each must contain a 'session-hosts' subnet."
  type = map(object({
    address_space = list(string)
    subnets = map(object({
      address_prefixes  = list(string)
      associate_nsg     = optional(bool, true)
      service_endpoints = optional(list(string), [])
    }))
  }))

  validation {
    condition     = toset(keys(var.avd_vnets)) == toset(["prod", "test", "dr"])
    error_message = "avd_vnets must contain exactly the keys prod, test and dr."
  }

  validation {
    condition     = alltrue([for k, v in var.avd_vnets : contains(keys(v.subnets), "session-hosts")])
    error_message = "Every avd_vnets entry must contain a 'session-hosts' subnet."
  }
}

variable "spoke_use_remote_gateways" {
  description = "AVD vnet uses the hub's VPN/ExpressRoute gateway. Requires gateway transit on the hub."
  type        = bool
  default     = false
}

# ---------------------------------------------------------------------------
# AVD host pools, workspaces and application groups (prod / test / dr)
# ---------------------------------------------------------------------------
variable "host_pools" {
  description = "Host pool settings keyed by environment. Keys must be exactly prod, test and dr. Each environment gets a resource group, host pool, workspace and desktop application group."
  type = map(object({
    location                         = optional(string)
    friendly_name                    = optional(string)
    description                      = optional(string)
    type                             = optional(string, "Pooled")
    load_balancer_type               = optional(string, "BreadthFirst")
    maximum_sessions_allowed         = optional(number, 10)
    personal_desktop_assignment_type = optional(string)
    start_vm_on_connect              = optional(bool, true)
    validate_environment             = optional(bool, false)
    custom_rdp_properties            = optional(string, "audiocapturemode:i:1;audiomode:i:0;")
    public_network_access            = optional(string, "Enabled")
    scaling_plan_enabled             = optional(bool, false)
    fslogix_replication_type         = optional(string)
    user_object_ids                  = optional(list(string), [])
  }))

  validation {
    condition     = toset(keys(var.host_pools)) == toset(["prod", "test", "dr"])
    error_message = "host_pools must contain exactly the keys prod, test and dr."
  }

  validation {
    condition     = alltrue([for k, v in var.host_pools : contains(["Pooled", "Personal"], v.type)])
    error_message = "host pool type must be Pooled or Personal."
  }
}

# ---------------------------------------------------------------------------
# Scaling plan (created for every host pool with scaling_plan_enabled = true)
# ---------------------------------------------------------------------------
variable "scaling_plan" {
  description = "Scaling plan settings. A plan is created per environment whose host pool has scaling_plan_enabled = true."
  type = object({
    time_zone     = string
    exclusion_tag = optional(string)
    schedules = list(object({
      name                                 = string
      days_of_week                         = list(string)
      ramp_up_start_time                   = string
      ramp_up_load_balancing_algorithm     = optional(string, "BreadthFirst")
      ramp_up_minimum_hosts_percent        = optional(number, 20)
      ramp_up_capacity_threshold_percent   = optional(number, 60)
      peak_start_time                      = string
      peak_load_balancing_algorithm        = optional(string, "BreadthFirst")
      ramp_down_start_time                 = string
      ramp_down_load_balancing_algorithm   = optional(string, "DepthFirst")
      ramp_down_minimum_hosts_percent      = optional(number, 10)
      ramp_down_capacity_threshold_percent = optional(number, 90)
      ramp_down_force_logoff_users         = optional(bool, false)
      ramp_down_wait_time_minutes          = optional(number, 30)
      ramp_down_notification_message       = optional(string, "Please save your work and log off. This session host will shut down shortly.")
      ramp_down_stop_hosts_when            = optional(string, "ZeroSessions")
      off_peak_start_time                  = string
      off_peak_load_balancing_algorithm    = optional(string, "DepthFirst")
    }))
  })
}

variable "scaling_plan_create_role_assignment" {
  description = "Grant the Azure Virtual Desktop service principal 'Desktop Virtualization Power On Off Contributor' on the resource groups of scaled host pools. Requires permission to read the service principal in Entra ID."
  type        = bool
  default     = true
}

# ---------------------------------------------------------------------------
# Azure Compute Gallery
# ---------------------------------------------------------------------------
variable "compute_gallery_description" {
  description = "Description of the Azure Compute Gallery holding session host images."
  type        = string
  default     = "Azure Virtual Desktop session host images"
}

# ---------------------------------------------------------------------------
# Monitoring
# ---------------------------------------------------------------------------
variable "log_analytics_retention_in_days" {
  description = "Data retention in days of the Log Analytics workspace."
  type        = number
  default     = 30
}

# ---------------------------------------------------------------------------
# FSLogix profile storage
# ---------------------------------------------------------------------------
variable "fslogix_storage_replication_type" {
  description = "Default replication type of the Standard FSLogix storage accounts (LRS, ZRS, GRS, ...). Override per environment with host_pools.<env>.fslogix_replication_type (for example LRS in regions without availability zones such as ukwest)."
  type        = string
  default     = "LRS"
}

variable "fslogix_share_quota_gb" {
  description = "Quota in GB of each FSLogix profile file share (Standard accounts: 1-5120, or up to 102400 with large file shares)."
  type        = number
  default     = 200
}

variable "fslogix_share_access_tier" {
  description = "Access tier of the FSLogix file shares (TransactionOptimized, Hot or Cool)."
  type        = string
  default     = "TransactionOptimized"
}

variable "fslogix_network_default_action" {
  description = "Default network action for the storage account firewall (Allow or Deny). The session host subnet is always allowed through a service endpoint."
  type        = string
  default     = "Deny"
}

variable "fslogix_allowed_ip_ranges" {
  description = "Public IPs/CIDRs allowed through the storage firewall (for example admin workstations)."
  type        = list(string)
  default     = []
}

variable "fslogix_azure_files_authentication" {
  description = "Identity-based authentication for Azure Files. directory_type is AADKERB (Entra Kerberos), AD (AD DS; requires active_directory) or AADDS. Null leaves it unconfigured."
  type = object({
    directory_type = string
    active_directory = optional(object({
      domain_name         = string
      domain_guid         = string
      domain_sid          = string
      storage_sid         = string
      forest_name         = string
      netbios_domain_name = string
    }))
  })
  default = null
}
