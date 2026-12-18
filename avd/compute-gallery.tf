# ---------------------------------------------------------------------------
# Azure Compute Gallery
# ---------------------------------------------------------------------------
moved {
  from = azurerm_shared_image_gallery.this
  to   = azurerm_shared_image_gallery.shared_image_gallery
}

resource "azurerm_shared_image_gallery" "shared_image_gallery" {
  name                = local.compute_gallery_name
  location            = var.location
  resource_group_name = azurerm_resource_group.resource_groups["images"].name
  description         = var.compute_gallery_description
  tags                = merge(local.tags, { Environment = local.environment_tag["shared"] })
}
