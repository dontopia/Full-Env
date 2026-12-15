resource "azurerm_user_assigned_identity" "aib" {
  name                = "id-avd-aib"
  resource_group_name = rg-avd-images-shared-uks-001
  location            = location-uks-001
}

resource "azurerm_role_definition" "aib" {
  name  = "AVD Image Builder - Image Creation"
  scope = rg-avd-images-shared-uks-001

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

  assignable_scopes = [rg-avd-images-shared-uks-001]
}

resource "azurerm_role_assignment" "aib" {
  scope              = rg-avd-images-shared-uks-001
  role_definition_id = azurerm_role_definition.aib.role_definition_resource_id
  principal_id       = azurerm_user_assigned_identity.aib.principal_id
  principal_type     = "ServicePrincipal"
}


resource "azurerm_shared_image_gallery" "avd" {
  name                = "galAvdImages"
  resource_group_name = rg-avd-images-shared-uks-001
  location            = location-uks-001
}

resource "azurerm_shared_image" "win11_avd" {
  name                     = "win11-avd-m365"
  gallery_name             = azurerm_shared_image_gallery.avd.name
  resource_group_name      = rg-avd-images-shared-uks-001
  location                 = location-uks-001
  os_type                  = "Windows"
  hyper_v_generation       = "V2"
  trusted_launch_supported = true

  identifier {
    publisher = "Microsoft"
    offer     = "Win11AVD"
    sku       = "m365-multisession"
  }
}
