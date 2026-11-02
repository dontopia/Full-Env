terraform {
  required_version = ">= 1.3.7, < 2.0.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.11"
    }
    azuread = {
      source  = "hashicorp/azuread"
      version = "~> 3.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.7"
    }
  }

  # Uncomment and configure to store state remotely.
  # backend "azurerm" {
  #   resource_group_name  = "rg-tfstate-prod-eus2-001"
  #   storage_account_name = "sttfstateprodeus2001"
  #   container_name       = "tfstate"
  #   key                  = "avd.tfstate"
  # }
}

provider "azurerm" {
  subscription_id = var.subscription_id

  # azurerm 5.x no longer registers resource providers by default.
  resource_provider_registrations = "none"
  resource_providers_to_register = [
    "Microsoft.Network",
    "Microsoft.Storage",
    "Microsoft.Compute",
    "Microsoft.DesktopVirtualization",
  ]

  features {
    resource_group {
      prevent_deletion_if_contains_resources = true
    }
  }
}

provider "azuread" {}
