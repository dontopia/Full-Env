# Hub and spoke (management + identity)
moved {
  from = azurerm_virtual_network.this
  to   = azurerm_virtual_network.virtual_networks
}

resource "azurerm_virtual_network" "virtual_networks" {
  for_each = local.vnets

  name                = local.vnet_names[each.key]
  location            = var.location
  resource_group_name = azurerm_resource_group.resource_groups[each.value.resource_group_key].name
  address_space       = each.value.address_space
  dns_servers         = length(var.dns_servers) > 0 ? var.dns_servers : null
}

moved {
  from = azurerm_subnet.this
  to   = azurerm_subnet.subnets
}

resource "azurerm_subnet" "subnets" {
  for_each = local.subnets

  name                 = each.value.name
  resource_group_name  = azurerm_resource_group.resource_groups[each.value.resource_group].name
  virtual_network_name = azurerm_virtual_network.virtual_networks[each.value.vnet_key].name
  address_prefixes     = each.value.address_prefixes

  dynamic "service_endpoint" {
    for_each = each.value.service_endpoints
    content {
      service = service_endpoint.value
    }
  }
}

moved {
  from = azurerm_network_security_group.this
  to   = azurerm_network_security_group.network_security_groups
}

resource "azurerm_network_security_group" "network_security_groups" {
  for_each = local.nsg_subnets

  name                = each.value.nsg_name
  location            = var.location
  resource_group_name = azurerm_resource_group.resource_groups[each.value.resource_group].name
}

moved {
  from = azurerm_subnet_network_security_group_association.this
  to   = azurerm_subnet_network_security_group_association.subnet_nsg_associations
}

resource "azurerm_subnet_network_security_group_association" "subnet_nsg_associations" {
  for_each = local.nsg_subnets

  subnet_id                 = azurerm_subnet.subnets[each.key].id
  network_security_group_id = azurerm_network_security_group.network_security_groups[each.key].id
}

# Hub -> spoke
resource "azurerm_virtual_network_peering" "hub_to_spoke" {
  for_each = var.spoke_vnets

  name                         = "peer-${local.vnet_names["hub"]}-to-${local.vnet_names[each.key]}"
  resource_group_name          = azurerm_resource_group.resource_groups["connectivity"].name
  virtual_network_name         = azurerm_virtual_network.virtual_networks["hub"].name
  remote_virtual_network_id    = azurerm_virtual_network.virtual_networks[each.key].id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = true
  allow_gateway_transit        = var.hub_allow_gateway_transit
}

# Spoke -> hub
resource "azurerm_virtual_network_peering" "spoke_to_hub" {
  for_each = var.spoke_vnets

  name                         = "peer-${local.vnet_names[each.key]}-to-${local.vnet_names["hub"]}"
  resource_group_name          = azurerm_resource_group.resource_groups[each.key].name
  virtual_network_name         = azurerm_virtual_network.virtual_networks[each.key].name
  remote_virtual_network_id    = azurerm_virtual_network.virtual_networks["hub"].id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = true
  use_remote_gateways          = var.spoke_use_remote_gateways

  depends_on = [azurerm_virtual_network_peering.hub_to_spoke]
}
