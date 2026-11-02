terraform {
  required_version = ">= 1.3.7, < 2.0.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.11"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.7"
    }
    time = {
      source  = "hashicorp/time"
      version = "~> 0.13"
    }
  }

  # Uncomment and configure to store state remotely. The AVD module reads this
  # state through terraform_remote_state (see avd/data.tf).
  # backend "azurerm" {
  #   resource_group_name  = "rg-tfstate-prod-eus2-001"
  #   storage_account_name = "sttfstateprodeus2001"
  #   container_name       = "tfstate"
  #   key                  = "landing-zone.tfstate"
  # }
}

provider "azurerm" {
  subscription_id = var.subscription_id

  # azurerm 5.x no longer registers resource providers by default.
  resource_provider_registrations = "none"
  resource_providers_to_register = [
    "Microsoft.Network",
    "Microsoft.KeyVault",
    "Microsoft.Storage",
  ]

  features {
    key_vault {
      purge_soft_delete_on_destroy    = false
      recover_soft_deleted_key_vaults = true
    }
    resource_group {
      prevent_deletion_if_contains_resources = true
    }
  }
}
