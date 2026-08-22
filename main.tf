resource "azurerm_vmware_netapp_volume_attachment" "this" {
  name              = var.name
  vmware_cluster_id = var.vmware_cluster_id
  netapp_volume_id  = var.netapp_volume_id

  dynamic "timeouts" {
    for_each = var.timeouts == null ? [] : [var.timeouts]

    # No `update` — the resource has no update operation, and the provider's schema omits the key.
    content {
      create = try(timeouts.value.create, null)
      read   = try(timeouts.value.read, null)
      delete = try(timeouts.value.delete, null)
    }
  }
}
