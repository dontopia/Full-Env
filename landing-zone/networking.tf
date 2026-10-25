# Hub and spoke (management + identity)
resource "azurerm_virtual_network" "this" {
  for_each = local.vnets

  name                = local.vnet_names[each.key]
  location            = var.location
  resource_group_name = azurerm_resource_group.this[each.value.resource_group_key].name
  address_space       = each.value.address_space
  dns_servers         = length(var.dns_servers) > 0 ? var.dns_servers : null
  tags                = local.tags
}

resource "azurerm_subnet" "this" {
  for_each = local.subnets

  name                 = each.value.name
  resource_group_name  = azurerm_resource_group.this[each.value.resource_group].name
  virtual_network_name = azurerm_virtual_network.this[each.value.vnet_key].name
  address_prefixes     = each.value.address_prefixes

  dynamic "service_endpoint" {
    for_each = each.value.service_endpoints
    content {
      service = service_endpoint.value
    }
  }
}

resource "azurerm_network_security_group" "this" {
  for_each = local.nsg_subnets

  name                = each.value.nsg_name
  location            = var.location
  resource_group_name = azurerm_resource_group.this[each.value.resource_group].name
  tags                = local.tags
}

resource "azurerm_subnet_network_security_group_association" "this" {
  for_each = local.nsg_subnets

  subnet_id                 = azurerm_subnet.this[each.key].id
  network_security_group_id = azurerm_network_security_group.this[each.key].id
}

# Hub -> spoke
resource "azurerm_virtual_network_peering" "hub_to_spoke" {
  for_each = var.spoke_vnets

  name                         = "peer-${local.vnet_names["hub"]}-to-${local.vnet_names[each.key]}"
  resource_group_name          = azurerm_resource_group.this["connectivity"].name
  virtual_network_name         = azurerm_virtual_network.this["hub"].name
  remote_virtual_network_id    = azurerm_virtual_network.this[each.key].id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = true
  allow_gateway_transit        = var.hub_allow_gateway_transit
}

# Spoke -> hub
resource "azurerm_virtual_network_peering" "spoke_to_hub" {
  for_each = var.spoke_vnets

  name                         = "peer-${local.vnet_names[each.key]}-to-${local.vnet_names["hub"]}"
  resource_group_name          = azurerm_resource_group.this[each.key].name
  virtual_network_name         = azurerm_virtual_network.this[each.key].name
  remote_virtual_network_id    = azurerm_virtual_network.this["hub"].id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = true
  use_remote_gateways          = var.spoke_use_remote_gateways

  depends_on = [azurerm_virtual_network_peering.hub_to_spoke]
}
