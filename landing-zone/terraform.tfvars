subscription_id = "00000000-0000-0000-0000-000000000000" # replace with your subscription ID

workload    = "lz"
environment = "prod"
location    = "uksouth"
instance    = "001"

# Extra tags merged with the CAF tags (Environment, Owner, Criticality, Application) set in locals.tf.
tags = {}

# Point at the domain controllers once they are deployed in the identity vnet.
dns_servers = []

# Main address space: 10.15.0.0/16, carved into /20 blocks (shared with the avd module):
#   hub 10.15.0.0/20 | management 10.15.16.0/20 | identity 10.15.32.0/20
#   avd prod 10.15.48.0/20 | avd test 10.15.64.0/20 | avd dr 10.15.80.0/20 | 10.15.96.0 onwards spare
hub_vnet = {
  address_space = ["10.15.0.0/20"]
  subnets = {
    GatewaySubnet       = { address_prefixes = ["10.15.0.0/27"] }
    AzureFirewallSubnet = { address_prefixes = ["10.15.1.0/26"] }
    shared-services     = { address_prefixes = ["10.15.3.0/24"] }
  }
}

spoke_vnets = {
  management = {
    address_space = ["10.15.16.0/20"]
    subnets = {
      mgmt-servers = {
        address_prefixes  = ["10.15.16.0/24"]
        service_endpoints = ["Microsoft.KeyVault"]
      }
      jumpbox = { address_prefixes = ["10.15.17.0/24"] }
    }
  }
  identity = {
    address_space = ["10.15.32.0/20"]
    subnets = {
      domain-controllers = { address_prefixes = ["10.15.32.0/24"] }
    }
  }
}

hub_allow_gateway_transit = false
spoke_use_remote_gateways = false

vm_admin_username        = "vmadmin"
vm_admin_password_length = 24

key_vault_sku                           = "standard"
key_vault_soft_delete_retention_days    = 90
key_vault_purge_protection_enabled      = true
key_vault_public_network_access_enabled = true

# Terraform writes secrets over the Key Vault data plane, so it must be able to
# reach the vault. Start with "Allow", or use "Deny" plus the IP Terraform runs
# from in key_vault_allowed_ip_ranges, and tighten once private endpoints exist.
key_vault_network_default_action = "Allow"
key_vault_allowed_ip_ranges      = []

# Object IDs of identities/groups that deploy VMs and must read the admin secrets.
key_vault_secrets_user_principal_ids = []
