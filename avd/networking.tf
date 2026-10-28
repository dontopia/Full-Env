# Per-environment (prod / test / dr) spoke virtual networks, each peered to the landing zone hub
resource "azurerm_virtual_network" "avd" {
  for_each = var.avd_vnets

  name                = local.vnet_names[each.key]
  location            = local.env_location[each.key]
  resource_group_name = azurerm_resource_group.this["network"].name
  address_space       = each.value.address_space
  dns_servers         = length(local.dns_servers) > 0 ? local.dns_servers : null
  tags                = merge(local.tags, { Environment = local.environment_tag[each.key] })
}

resource "azurerm_subnet" "avd" {
  for_each = local.subnets

  name                 = each.value.name
  resource_group_name  = azurerm_resource_group.this["network"].name
  virtual_network_name = azurerm_virtual_network.avd[each.value.env].name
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
  location            = local.env_location[each.value.env]
  resource_group_name = azurerm_resource_group.this["network"].name
  tags                = merge(local.tags, { Environment = local.environment_tag[each.value.env] })
}

resource "azurerm_subnet_network_security_group_association" "avd" {
  for_each = local.nsg_subnets

  subnet_id                 = azurerm_subnet.avd[each.key].id
  network_security_group_id = azurerm_network_security_group.avd[each.key].id
}

# Hub -> AVD (created in the landing zone's hub resource group)
resource "azurerm_virtual_network_peering" "hub_to_avd" {
  for_each = var.avd_vnets

  name                         = local.hub_peering_names[each.key]
  resource_group_name          = local.lz.hub_resource_group_name
  virtual_network_name         = local.lz.hub_vnet_name
  remote_virtual_network_id    = azurerm_virtual_network.avd[each.key].id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = true
  allow_gateway_transit        = local.lz.hub_allow_gateway_transit
}

# AVD -> hub
resource "azurerm_virtual_network_peering" "avd_to_hub" {
  for_each = var.avd_vnets

  name                         = local.avd_peering_names[each.key]
  resource_group_name          = azurerm_resource_group.this["network"].name
  virtual_network_name         = azurerm_virtual_network.avd[each.key].name
  remote_virtual_network_id    = local.lz.hub_vnet_id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = true
  use_remote_gateways          = var.spoke_use_remote_gateways

  depends_on = [azurerm_virtual_network_peering.hub_to_avd]
}
