moved {
  from = azurerm_resource_group.this
  to   = azurerm_resource_group.resource_groups
}

resource "azurerm_resource_group" "resource_groups" {
  for_each = local.resource_groups

  name     = each.value.name
  location = each.value.location
  tags     = merge(local.tags, { Environment = local.environment_tag[each.value.environment] })
}
