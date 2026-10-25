# Consumes outputs from the landing-zone module (hub vnet, DNS, Key Vault, tags).
# Defaults to the local state file of ../landing-zone. For a remote backend set,
# for example:
#   landing_zone_state_backend = "azurerm"
#   landing_zone_state_config  = {
#     resource_group_name  = "rg-tfstate-prod-eus2-001"
#     storage_account_name = "sttfstateprodeus2001"
#     container_name       = "tfstate"
#     key                  = "landing-zone.tfstate"
#   }
data "terraform_remote_state" "landing_zone" {
  backend = var.landing_zone_state_backend
  config  = var.landing_zone_state_config
}

# First-party Azure Virtual Desktop service principal, used by scaling plans to
# power session hosts on and off.
data "azuread_service_principal" "avd" {
  count = var.scaling_plan_create_role_assignment ? 1 : 0

  client_id = "9cdead84-a844-4324-93f2-b2e6bb768d07"
}
