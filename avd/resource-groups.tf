resource "azurerm_resource_group" "this" {
  for_each = local.resource_groups

  name     = each.value.name
  location = each.value.location
  tags     = merge(local.tags, { environment = each.value.environment })
}
