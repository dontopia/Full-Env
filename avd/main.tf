# ---------------------------------------------------------------------------
# Azure Compute Gallery
# ---------------------------------------------------------------------------
resource "azurerm_shared_image_gallery" "this" {
  name                = local.compute_gallery_name
  location            = var.location
  resource_group_name = azurerm_resource_group.this["shared"].name
  description         = var.compute_gallery_description
  tags                = merge(local.tags, { environment = "shared" })
}

# ---------------------------------------------------------------------------
# FSLogix profile storage (Standard, Azure Files)
# ---------------------------------------------------------------------------
resource "random_string" "storage_suffix" {
  length  = 4
  lower   = true
  upper   = false
  numeric = true
  special = false
}

resource "azurerm_storage_account" "fslogix" {
  name                = local.fslogix_storage_account_name
  location            = var.location
  resource_group_name = azurerm_resource_group.this["shared"].name

  account_kind             = "StorageV2"
  account_tier             = "Standard"
  account_replication_type = var.fslogix_storage_replication_type
  access_tier              = "Hot"

  min_tls_version                 = "TLS1_2"
  https_traffic_only_enabled      = true
  allow_nested_items_to_be_public = false
  large_file_share_enabled        = true
  default_to_oauth_authentication = true

  network_rules {
    default_action             = var.fslogix_network_default_action
    bypass                     = ["AzureServices"]
    ip_rules                   = var.fslogix_allowed_ip_ranges
    virtual_network_subnet_ids = [azurerm_subnet.avd["session-hosts"].id]
  }

  dynamic "azure_files_authentication" {
    for_each = var.fslogix_azure_files_authentication == null ? [] : [var.fslogix_azure_files_authentication]
    content {
      directory_type = azure_files_authentication.value.directory_type

      dynamic "active_directory" {
        for_each = azure_files_authentication.value.active_directory == null ? [] : [azure_files_authentication.value.active_directory]
        content {
          domain_name         = active_directory.value.domain_name
          domain_guid         = active_directory.value.domain_guid
          domain_sid          = active_directory.value.domain_sid
          storage_sid         = active_directory.value.storage_sid
          forest_name         = active_directory.value.forest_name
          netbios_domain_name = active_directory.value.netbios_domain_name
        }
      }
    }
  }

  tags = merge(local.tags, { environment = "shared" })

  lifecycle {
    precondition {
      condition     = length(local.fslogix_storage_account_name) <= 24
      error_message = "The generated storage account name '${local.fslogix_storage_account_name}' exceeds 24 characters. Shorten 'workload' or use a region listed in local.region_short_names."
    }
  }
}

resource "azurerm_storage_share" "fslogix" {
  for_each = var.host_pools

  name               = local.fslogix_share_names[each.key]
  storage_account_id = azurerm_storage_account.fslogix.id
  quota              = var.fslogix_share_quota_gb
  access_tier        = var.fslogix_share_access_tier
  enabled_protocol   = "SMB"
}
