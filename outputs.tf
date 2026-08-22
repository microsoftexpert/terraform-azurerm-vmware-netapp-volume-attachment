# ---------------------------------------------------------------------------------------------------------------------
# Identity
# ---------------------------------------------------------------------------------------------------------------------

output "id" {
  description = <<-EOT
    The Resource ID of the NetApp volume attachment. Note it is a DATASTORE ID --
    ".../privateClouds/<cloud>/clusters/<cluster>/dataStores/<name>" -- and its path runs through the CLUSTER, which
    is the structural confirmation that the attachment is per cluster rather than per private cloud.
  EOT
  value       = azurerm_vmware_netapp_volume_attachment.this.id
}

output "name" {
  description = "The attachment's name. Force-new -- changing it detaches and reattaches the datastore, which vSphere sees as a datastore disappearing."
  value       = azurerm_vmware_netapp_volume_attachment.this.name
}

# ---------------------------------------------------------------------------------------------------------------------
# The AVS side, raw and parsed
# ---------------------------------------------------------------------------------------------------------------------

output "vmware_cluster_id" {
  description = "The Azure VMware Solution cluster the datastore is attached to. Force-new. Note the attachment is per cluster, not per private cloud."
  value       = azurerm_vmware_netapp_volume_attachment.this.vmware_cluster_id
}

output "private_cloud_id" {
  description = <<-EOT
    The Resource ID of the private cloud the target cluster belongs to, parsed off the cluster ID.

    Emitted because it is the join key a review needs: "which private cloud is this storage in?" cannot be answered
    from the attachment's own fields without doing this parse, and the attachment does not accept a private cloud ID.
  EOT
  value       = try(join("/", slice(split("/", azurerm_vmware_netapp_volume_attachment.this.vmware_cluster_id), 0, 9)), null)
}

output "private_cloud_name" {
  description = "The private cloud's name, parsed off the cluster ID."
  value       = try(split("/", azurerm_vmware_netapp_volume_attachment.this.vmware_cluster_id)[8], null)
}

output "cluster_name" {
  description = "The target cluster's name, parsed off the cluster ID. This is the cluster whose hosts can see the datastore -- and only this one."
  value       = try(split("/", azurerm_vmware_netapp_volume_attachment.this.vmware_cluster_id)[10], null)
}

output "resource_group_name" {
  description = "The resource group holding the private cloud and the cluster, parsed off the cluster ID. Note this is the AVS side's resource group; the volume's may differ."
  value       = try(split("/", azurerm_vmware_netapp_volume_attachment.this.vmware_cluster_id)[4], null)
}

output "vmware_cluster_subscription_id" {
  description = "The subscription GUID in the cluster ID."
  value       = try(split("/", azurerm_vmware_netapp_volume_attachment.this.vmware_cluster_id)[2], null)
}

# ---------------------------------------------------------------------------------------------------------------------
# The NetApp side, raw and parsed
# ---------------------------------------------------------------------------------------------------------------------

output "netapp_volume_id" {
  description = "The Azure NetApp Files volume providing the datastore. Force-new. Its protocol, network features, region and service level are properties of the volume, not of this attachment."
  value       = azurerm_vmware_netapp_volume_attachment.this.netapp_volume_id
}

output "netapp_volume_name" {
  description = "The volume's name, parsed off the volume ID."
  value       = try(split("/", azurerm_vmware_netapp_volume_attachment.this.netapp_volume_id)[12], null)
}

output "netapp_capacity_pool_name" {
  description = <<-EOT
    The capacity pool the volume sits in, parsed off the volume ID.

    Worth emitting on its own because the pool is where the SERVICE LEVEL lives: changing a volume's service level
    moves it to a different pool, which changes the volume's Resource ID and therefore forces this attachment to be
    replaced.
  EOT
  value       = try(split("/", azurerm_vmware_netapp_volume_attachment.this.netapp_volume_id)[10], null)
}

output "netapp_account_name" {
  description = "The NetApp account holding the capacity pool and volume, parsed off the volume ID."
  value       = try(split("/", azurerm_vmware_netapp_volume_attachment.this.netapp_volume_id)[8], null)
}

output "netapp_volume_resource_group_name" {
  description = "The resource group holding the NetApp volume, parsed off the volume ID. It need not be the AVS side's resource group, and often is not."
  value       = try(split("/", azurerm_vmware_netapp_volume_attachment.this.netapp_volume_id)[4], null)
}

output "netapp_volume_subscription_id" {
  description = "The subscription GUID in the volume ID."
  value       = try(split("/", azurerm_vmware_netapp_volume_attachment.this.netapp_volume_id)[2], null)
}

# ---------------------------------------------------------------------------------------------------------------------
# Cross-service facts a plan does not surface
# ---------------------------------------------------------------------------------------------------------------------

output "volume_and_cluster_are_in_the_same_subscription" {
  description = <<-EOT
    Whether the two IDs name the same subscription, compared case-insensitively.

    This module REPORTS rather than refuses, because a cross-subscription pairing is not categorically illegal --
    Microsoft's guidance to keep the volume and the private cloud in the same subscription (and availability zone)
    is a performance recommendation, not an API rule.

    What is NOT a recommendation is the attachment's own placement: see
    `attachment_is_created_in_the_providers_subscription`.
  EOT
  value       = lower(try(split("/", azurerm_vmware_netapp_volume_attachment.this.vmware_cluster_id)[2], "")) == lower(try(split("/", azurerm_vmware_netapp_volume_attachment.this.netapp_volume_id)[2], "?"))
}

output "attachment_is_created_in_the_providers_subscription" {
  description = <<-EOT
    Constant `true`. The provider builds this attachment's Resource ID from the resource group, private cloud and
    cluster names taken out of `vmware_cluster_id`, but from the subscription the CALLER'S PROVIDER is pointed at --
    not the subscription inside that ID.

    Emitted as a constant because the failure is disguised: a cluster ID from another subscription produces a
    perfectly well-formed ID for a cluster that does not exist there, and the create fails as a not-found. Nothing
    reports a subscription mismatch. Point the provider at the cluster's subscription, or use an aliased provider.
  EOT
  value       = true
}

output "attachment_is_per_cluster_not_per_private_cloud" {
  description = <<-EOT
    Constant `true`. One attachment makes the datastore visible to ONE cluster. A private cloud with three clusters
    that all need the storage needs three attachments against the same volume.

    Emitted as a constant because the wrong assumption produces no error at all: the attachment succeeds, and the
    datastore is simply absent from the clusters nobody attached it to.
  EOT
  value       = true
}

output "destroy_removes_the_datastore_not_the_volume_or_its_data" {
  description = <<-EOT
    Constant `true`. Destroying this attachment removes the volume's role as a datastore. Microsoft documents that
    the delete "only removes the Azure NetApp Files volume as a datastore and it doesn't delete the data or the Azure
    NetApp Files volume", and that no maintenance window is required for the operation itself.

    Emitted as a constant because the two halves point opposite ways and both matter: the DATA is safe, so a destroy
    is recoverable by reattaching -- but vSphere still sees the datastore disappear, and nothing in Terraform can see
    what is running on it.
  EOT
  value       = true
}

output "changing_the_volume_service_level_forces_replacement" {
  description = <<-EOT
    Constant `true`. Changing an Azure NetApp Files volume's service level moves it to a different capacity pool,
    which CHANGES THE VOLUME'S RESOURCE ID. Because `netapp_volume_id` is force-new, that surfaces here as a proposed
    destroy-and-recreate of the attachment.

    Emitted as a constant because the diff looks wrong and is not: Microsoft's own remediation for the metadata
    mismatch a service-level change causes is to re-create the datastore against the new volume ID, which is exactly
    what the plan proposes. Accepting it is correct; the datastore is briefly detached while it happens.
  EOT
  value       = true
}

output "volume_must_be_nfsv3_with_standard_network_features" {
  description = <<-EOT
    Constant `true`. The volume behind an AVS datastore must be an NFSv3 volume created with the "Azure VMware
    Solution Datastore" protocol option and with **Standard** network features, reachable from the private cloud.

    Emitted as a constant because none of it is checkable from here -- the module holds an ID, not the volume -- and
    because the resulting apply error names THIS resource while the fix is entirely in the volume's own module.
  EOT
  value       = true
}

output "documented_default_maximum_datastores" {
  description = <<-EOT
    `64` -- the documented default maximum number of Azure NetApp Files datastores. It is a service default rather
    than a hard ceiling, and it is not visible from inside a plan.

    Emitted because an estate that grows datastores one module instance at a time has no other place to notice it
    approaching the limit.
  EOT
  value       = 64
}

# ---------------------------------------------------------------------------------------------------------------------
# Nothing here is sensitive, and nothing is redacted. The provider's read for this resource performs no key- or
# secret-listing call: it fetches the datastore and returns the volume ID and the cluster ID it was built from. This
# module accepts no credential and emits none.
# ---------------------------------------------------------------------------------------------------------------------
