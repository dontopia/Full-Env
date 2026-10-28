# ---------------------------------------------------------------------------
# Azure Compute Gallery
# ---------------------------------------------------------------------------
resource "azurerm_shared_image_gallery" "this" {
  name                = local.compute_gallery_name
  location            = var.location
  resource_group_name = azurerm_resource_group.this["images"].name
  description         = var.compute_gallery_description
  tags                = merge(local.tags, { Environment = local.environment_tag["shared"] })
}
