#  Old resources, kept in for reference

/*
resource "azurerm_user_assigned_identity" "aib" {
  name                = "id-avd-aib"
  resource_group_name = azurerm_resource_group.this["images"].name
  location            = var.location
}

resource "azurerm_role_definition" "aib" {
  name  = "AVD Image Builder - Image Creation"
  scope = azurerm_resource_group.this["images"].id

  permissions {
    actions = [
      "Microsoft.Compute/galleries/read",
      "Microsoft.Compute/galleries/images/read",
      "Microsoft.Compute/galleries/images/versions/read",
      "Microsoft.Compute/galleries/images/versions/write",
      "Microsoft.Compute/images/read",
      "Microsoft.Compute/images/write",
      "Microsoft.Compute/images/delete",
    ]
  }

  assignable_scopes = [azurerm_resource_group.this["images"].id]
}

resource "azurerm_role_assignment" "aib" {
  scope              = azurerm_resource_group.this["images"].id
  role_definition_id = azurerm_role_definition.aib.role_definition_resource_id
  principal_id       = azurerm_user_assigned_identity.aib.principal_id
  principal_type     = "ServicePrincipal"
}


resource "azurerm_shared_image_gallery" "avd" {
  name                = "galAvdImages"
  resource_group_name = azurerm_resource_group.this["images"].name
  location            = var.location
}

resource "azurerm_shared_image" "win11_avd" {
  name                     = "win11-avd-m365"
  gallery_name             = azurerm_shared_image_gallery.avd.name
  resource_group_name      = azurerm_resource_group.this["images"].name
  location                 = var.location
  os_type                  = "Windows"
  hyper_v_generation       = "V2"
  trusted_launch_supported = true

  identifier {
    publisher = "Microsoft"
    offer     = "Win11AVD"
    sku       = "m365-multisession"
  }
}

resource "azurerm_storage_account" "aib" {
  name                = "st${var.workload}aib${local.location_short}${random_string.storage_suffix.result}"
  location            = var.location
  resource_group_name = azurerm_resource_group.this["profiles"].name

  account_kind             = "StorageV2"
  account_tier             = "Standard"
  account_replication_type = "LRS"

  shared_access_key_enabled       = false
  default_to_oauth_authentication = true
  min_tls_version                 = "TLS1_2"
  https_traffic_only_enabled      = true
  allow_nested_items_to_be_public = false

  tags = merge(local.tags, { Environment = local.environment_tag["shared"] })
}

resource "azurerm_role_assignment" "aib_storage_blob_reader" {
  scope                = azurerm_storage_account.aib.id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = azurerm_user_assigned_identity.aib.principal_id
  principal_type       = "ServicePrincipal"
}


*/