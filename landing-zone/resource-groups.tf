moved {
  from = azurerm_resource_group.this
  to   = azurerm_resource_group.resource_groups
}

resource "azurerm_resource_group" "resource_groups" {
  for_each = local.resource_groups

  name     = each.value
  location = var.location
  tags     = local.tags
}
