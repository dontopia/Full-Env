# AVD spoke virtual network, peered to the landing zone hub
resource "azurerm_virtual_network" "avd" {
  name                = local.vnet_name
  location            = var.location
  resource_group_name = azurerm_resource_group.this["shared"].name
  address_space       = var.avd_vnet.address_space
  dns_servers         = length(local.dns_servers) > 0 ? local.dns_servers : null
  tags                = merge(local.tags, { environment = "shared" })
}

resource "azurerm_subnet" "avd" {
  for_each = local.subnets

  name                 = each.value.name
  resource_group_name  = azurerm_resource_group.this["shared"].name
  virtual_network_name = azurerm_virtual_network.avd.name
  address_prefixes     = each.value.address_prefixes

  dynamic "service_endpoint" {
    for_each = each.value.service_endpoints
    content {
      service = service_endpoint.value
    }
  }
}

resource "azurerm_network_security_group" "avd" {
  for_each = local.nsg_subnets

  name                = each.value.nsg_name
  location            = var.location
  resource_group_name = azurerm_resource_group.this["shared"].name
  tags                = merge(local.tags, { environment = "shared" })
}

resource "azurerm_subnet_network_security_group_association" "avd" {
  for_each = local.nsg_subnets

  subnet_id                 = azurerm_subnet.avd[each.key].id
  network_security_group_id = azurerm_network_security_group.avd[each.key].id
}

# Hub -> AVD (created in the landing zone's hub resource group)
resource "azurerm_virtual_network_peering" "hub_to_avd" {
  name                         = local.hub_peering_name
  resource_group_name          = local.lz.hub_resource_group_name
  virtual_network_name         = local.lz.hub_vnet_name
  remote_virtual_network_id    = azurerm_virtual_network.avd.id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = true
  allow_gateway_transit        = local.lz.hub_allow_gateway_transit
}

# AVD -> hub
resource "azurerm_virtual_network_peering" "avd_to_hub" {
  name                         = local.avd_peering_name
  resource_group_name          = azurerm_resource_group.this["shared"].name
  virtual_network_name         = azurerm_virtual_network.avd.name
  remote_virtual_network_id    = local.lz.hub_vnet_id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = true
  use_remote_gateways          = var.spoke_use_remote_gateways

  depends_on = [azurerm_virtual_network_peering.hub_to_avd]
}
