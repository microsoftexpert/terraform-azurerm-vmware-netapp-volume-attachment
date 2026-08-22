# ---------------------------------------------------------------------------------------------------------------------
# Primary identity
#
# Attaches an Azure NetApp Files volume to an Azure VMware Solution cluster as an external NFS datastore -- capacity for
# the vSphere estate that does not consume vSAN, and therefore does not require buying more hosts.
#
# **This is the cross-service join in the family**, and the only module here that reaches outside `Microsoft.AVS`.
# It takes one ID from the AVS side and one from `Microsoft.NetApp`, and creates the relationship between them.
#
# Every argument is force-new, and the provider's schema confirms it by omitting `update` from the timeouts block:
# there is no update operation. An attachment is created or destroyed, never modified.
#
# **The state of neither side is validated by this module**, because neither is knowable from inside it: the volume
# must be NFSv3 with Standard network features, in a subnet the cluster can reach, and in the same region. All of that
# fails at apply rather than at plan. What the module CAN check is the SHAPE of the two IDs -- and it does, because the
# provider validates only one of them and accepts any non-empty string for the other.
# ---------------------------------------------------------------------------------------------------------------------

variable "name" {
  description = <<-EOT
    The name of the attachment, which becomes the datastore's name in vSphere and the last segment of the attachment's
    Resource ID (".../clusters/<cluster>/dataStores/<name>").

    Immutable: changing it forces a new attachment to be created -- which detaches the datastore and reattaches it.
    **vSphere sees that as a datastore disappearing**, so anything running from it is affected.

    Name it after the datastore's purpose rather than after the volume, since the volume ID already records which
    volume it is.

    The provider applies only StringIsNotEmpty here, so a whitespace-only name reaches the API. The checks below catch
    the two shapes that cannot survive being placed in a Resource ID.
  EOT
  type        = string

  validation {
    condition     = length(trimspace(var.name)) > 0
    error_message = "name must not be empty or only whitespace. The provider applies StringIsNotEmpty, which rejects \"\" but accepts \" \" -- and the name becomes a segment of the attachment's Resource ID."
  }

  validation {
    condition     = !can(regex("/", var.name))
    error_message = "name may not contain a forward slash. It is the final segment of the attachment's Resource ID (.../clusters/<cluster>/dataStores/<name>), so a slash makes the ID unparseable."
  }
}

variable "vmware_cluster_id" {
  description = <<-EOT
    The Resource ID of the Azure VMware Solution cluster to attach the datastore to, in the form
    "/subscriptions/<guid>/resourceGroups/<name>/providers/Microsoft.AVS/privateClouds/<cloud>/clusters/<cluster>".
    Wire this from `terraform-azurerm-vmware-cluster`'s `id` output.

    Immutable: changing it forces a new attachment to be created.

    The attachment is per **cluster**, not per private cloud. A datastore that several clusters need is several
    attachments -- one per cluster -- against the same volume.

    THE ATTACHMENT'S OWN ID IS NOT DERIVED ENTIRELY FROM THIS ONE. The provider takes the resource group, private
    cloud and cluster names from this ID, but the SUBSCRIPTION from whatever subscription the caller's provider is
    pointed at. Passing a cluster ID from a different subscription therefore builds an ID for a cluster that does not
    exist, and the create fails as a not-found rather than as a mismatch. See the
    `volume_and_cluster_are_in_the_same_subscription` output and its sibling constants.

    The provider validates this field by parsing it as an AVS cluster ID, CASE-SENSITIVELY -- it uses the strict
    parser, not the case-insensitive one. The check below restates that rule with a message that names the likely
    mistake.
  EOT
  type        = string

  validation {
    condition     = can(regex("^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft[.]AVS/privateClouds/[^/]+/clusters/[^/]+$", var.vmware_cluster_id))
    error_message = "vmware_cluster_id must be an AVS cluster Resource ID with exactly this casing: /subscriptions/<guid>/resourceGroups/<name>/providers/Microsoft.AVS/privateClouds/<cloud>/clusters/<cluster>. The provider parses it case-sensitively, so \"resourcegroups\" or \"microsoft.avs\" is rejected upstream too."
  }

  validation {
    condition     = !can(regex("^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft[.]AVS/privateClouds/[^/]+$", var.vmware_cluster_id))
    error_message = "vmware_cluster_id is a PRIVATE CLOUD ID, not a cluster ID. An attachment is made to one cluster; a private cloud with three clusters needs three attachments. Use the cluster module's id output, not the private cloud module's."
  }
}

variable "netapp_volume_id" {
  description = <<-EOT
    The Resource ID of the Azure NetApp Files volume to attach, in the form
    "/subscriptions/<guid>/resourceGroups/<name>/providers/Microsoft.NetApp/netAppAccounts/<account>/capacityPools/<pool>/volumes/<volume>".
    Wire this from the NetApp volume module's `id` output.

    Immutable: changing it forces a new attachment to be created.

    **The provider applies NO ID validation to this field** -- only StringIsNotEmpty -- so any non-empty string reaches
    the API and fails there. That is why this module checks the shape itself, matching case-insensitively because
    Azure Resource ID segment keys are, and the provider imposes no casing of its own here.

    **The volume has real prerequisites this module cannot check**, and each one fails at apply rather than at plan:
      * it must be an **NFSv3** volume created with the "Azure VMware Solution Datastore" protocol option -- an SMB
        volume cannot be a vSphere datastore;
      * it must be created with **Standard network features**, in a subnet the AVS cluster can reach;
      * it must be in the **same region** as the private cloud, and Microsoft recommends the same availability zone
        and the same subscription;
      * its service level and size are properties of the volume, not of this attachment.

    ONE OF THOSE HAS A TERRAFORM CONSEQUENCE WORTH KNOWING: changing the volume's SERVICE LEVEL moves it to a
    different capacity pool, which changes the volume's Resource ID. Because this field is force-new, that shows up
    here as a proposed destroy-and-recreate of the attachment -- which is, as it happens, exactly the remediation
    Microsoft documents for the resulting metadata mismatch. It is not a spurious diff.

    The volume's own module owns all of the above. A failure here is almost always a statement about the volume rather
    than about the attachment.
  EOT
  type        = string

  validation {
    condition     = can(regex("^/subscriptions/[^/]+/resourcegroups/[^/]+/providers/microsoft[.]netapp/netappaccounts/[^/]+/capacitypools/[^/]+/volumes/[^/]+$", lower(var.netapp_volume_id)))
    error_message = "netapp_volume_id must be an Azure NetApp Files VOLUME Resource ID: /subscriptions/<guid>/resourceGroups/<name>/providers/Microsoft.NetApp/netAppAccounts/<account>/capacityPools/<pool>/volumes/<volume>."
  }

  validation {
    condition     = !can(regex("^/subscriptions/[^/]+/resourcegroups/[^/]+/providers/microsoft[.]netapp/netappaccounts/[^/]+/capacitypools/[^/]+$", lower(var.netapp_volume_id)))
    error_message = "netapp_volume_id is a CAPACITY POOL ID, not a volume ID. A datastore is backed by one volume; the pool it sits in is chosen by the volume, not here."
  }

  validation {
    condition     = !can(regex("/providers/microsoft[.]avs/", lower(var.netapp_volume_id)))
    error_message = "netapp_volume_id is a Microsoft.AVS Resource ID. This field takes the Microsoft.NetApp volume; the AVS side of the relationship is vmware_cluster_id."
  }
}

# ---------------------------------------------------------------------------------------------------------------------
# Universal tail -- this resource type supports no tags, and has no update operation
# ---------------------------------------------------------------------------------------------------------------------

variable "timeouts" {
  description = <<-EOT
    Optional operation timeouts (Go duration strings, e.g. "60m").
      create = the provider's default is 30m
      read   = the provider's default is 5m
      delete = the provider's default is 30m

    **There is deliberately no `update` key, because the resource has no update operation** -- the provider's own
    schema omits it, and the resource implements no update function at all. Every argument is force-new, so there is
    nothing an update could change.

    **A destroy detaches the datastore.** vSphere sees a datastore disappear, so migrate or power off anything
    running from it first. Nothing in Terraform can check that: vSphere inventory is not visible to the azurerm
    provider, so a plan that removes this attachment looks exactly like any other removal.

    What a destroy does NOT do is delete the volume or its data -- Microsoft documents the delete as removing the
    volume's role as a datastore only. The datastore can be reattached.

    Object-type conversion silently discards keys this schema does not declare, so writing `update` here is dropped
    without an error rather than rejected.

    **No `tags` variable: this resource type supports none.**
  EOT
  type = object({
    create = optional(string)
    read   = optional(string)
    delete = optional(string)
  })
  default = null

  validation {
    condition     = try(var.timeouts.create, null) == null ? true : can(regex("^(0|([0-9]+([.][0-9]+)?(ns|us|ms|s|m|h))+)$", var.timeouts.create))
    error_message = "timeouts.create must be a Go duration such as \"30m\", \"90s\" or \"1h\"."
  }

  validation {
    condition     = try(var.timeouts.read, null) == null ? true : can(regex("^(0|([0-9]+([.][0-9]+)?(ns|us|ms|s|m|h))+)$", var.timeouts.read))
    error_message = "timeouts.read must be a Go duration such as \"5m\"."
  }

  validation {
    condition     = try(var.timeouts.delete, null) == null ? true : can(regex("^(0|([0-9]+([.][0-9]+)?(ns|us|ms|s|m|h))+)$", var.timeouts.delete))
    error_message = "timeouts.delete must be a Go duration such as \"30m\"."
  }
}
