resource "azurerm_resource_group" "this" {
  for_each = local.resource_groups

  name     = each.value
  location = var.location
  tags     = local.tags
}
