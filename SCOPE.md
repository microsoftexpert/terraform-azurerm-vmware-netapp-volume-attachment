# SCOPE — `terraform-azurerm-vmware-netapp-volume-attachment`

## Design intent

Attaches an Azure NetApp Files volume to an Azure VMware Solution cluster as an external NFS datastore — capacity for the
vSphere estate that does not consume vSAN, and therefore does not require buying more hosts. The keystone
`azurerm_vmware_netapp_volume_attachment` is named `this`.

**This is the cross-service join in the family**, and the only module here that reaches outside `Microsoft.AVS`. It takes
one ID from the AVS side and one from `Microsoft.NetApp` and creates the relationship between them. Its practical value
is a cost one: adding a datastore is dramatically cheaper than adding hosts, so it is the answer to "the estate is out of
storage but has plenty of compute".

## In scope

- `azurerm_vmware_netapp_volume_attachment` — a single keystone resource named `this`.

## Out of scope / consumed by id

- **The Azure VMware Solution cluster** — owned by `terraform-azurerm-vmware-cluster`, consumed by `id` as
  `vmware_cluster_id`. Note the attachment is per **cluster**, not per private cloud: a datastore several clusters need is
  several attachments against the same volume.
- **The Azure NetApp Files volume** — owned by the NetApp volume module, consumed by `id`. Everything that makes a volume
  *usable* as a datastore belongs to that module, not this one: its **NFS protocol**, its **delegated subnet**, its
  region, its capacity pool, its service level and its size. See *Provider gotchas* — each of those is an apply-time
  failure here.
- **The NetApp account and capacity pool** the volume lives in.
- **The private cloud.** This resource attaches to a cluster; the private cloud is the cluster module's concern.
- **Datastore configuration inside vSphere.** Once attached, the datastore is a vCenter object — mount state, multipathing
  and what runs on it are invisible to the azurerm provider, which is why the destroy warning here cannot be enforced by a
  plan.
- **Capacity management.** Resizing the volume is the volume module's job, and it happens without this attachment
  changing at all.

## Consumes

| Input | Type | Source module |
|---|---|---|
| `vmware_cluster_id` | `string` | `terraform-azurerm-vmware-cluster` → `id` |
| `netapp_volume_id` | `string` | the NetApp volume module → `id` — **must be an NFS volume in a delegated subnet** |
| `name` | `string` | caller decision — name it after the datastore's purpose |

## 🔑 Required Azure RBAC Roles / Permissions

| Scope | Role / permission | Why |
|---|---|---|
| The AVS cluster | **Contributor**, or a custom role with `Microsoft.AVS/privateClouds/clusters/*` | The attachment is created against the cluster. |
| The NetApp volume | read on `Microsoft.NetApp/netAppAccounts/capacityPools/volumes` | The attachment references the volume. |

> ⚠️ **Two resource providers, two grants.** A role covering only `Microsoft.AVS/*` fails on the volume reference, and one
> covering only `Microsoft.NetApp/*` fails before that. This is the module in the family most likely to hit a
> partial-permission failure, because it is the only one spanning services.

## Azure Prerequisites

- The **`Microsoft.AVS`** and **`Microsoft.NetApp`** resource providers registered on the subscription.
- An existing **AVS cluster** — `terraform-azurerm-vmware-cluster`.
- An existing **Azure NetApp Files volume** that satisfies all of the following, none of which this module can check:
  - the **NFS** protocol — an SMB volume cannot be a vSphere datastore;
  - a **delegated subnet** the AVS cluster can reach;
  - the **same region** as the private cloud;
  - a capacity pool with room for it.
- Before a destroy: **workloads migrated or powered off**, because vSphere will see the datastore disappear.

## Emits

| Output | Description | Kind |
|---|---|---|
| `id` |  | Passthrough |
| `name` | The attachment's name | Passthrough |
| `vmware_cluster_id` | The Azure VMware Solution cluster the datastore is attached to | Passthrough |
| `private_cloud_id` |  | Derived |
| `private_cloud_name` | The private cloud's name, parsed off the cluster ID | Derived |
| `cluster_name` | The target cluster's name, parsed off the cluster ID | Derived |
| `resource_group_name` | The resource group holding the private cloud and the cluster, parsed off the cluster ID | Derived |
| `vmware_cluster_subscription_id` | The subscription GUID in the cluster ID | Derived |
| `netapp_volume_id` | The Azure NetApp Files volume providing the datastore | Passthrough |
| `netapp_volume_name` | The volume's name, parsed off the volume ID | Derived |
| `netapp_capacity_pool_name` |  | Derived |
| `netapp_account_name` | The NetApp account holding the capacity pool and volume, parsed off the volume ID | Derived |
| `netapp_volume_resource_group_name` | The resource group holding the NetApp volume, parsed off the volume ID | Derived |
| `netapp_volume_subscription_id` | The subscription GUID in the volume ID | Derived |
| `volume_and_cluster_are_in_the_same_subscription` |  | Derived |
| `attachment_is_created_in_the_providers_subscription` |  | Constant |
| `attachment_is_per_cluster_not_per_private_cloud` |  | Constant |
| `destroy_removes_the_datastore_not_the_volume_or_its_data` |  | Constant |
| `changing_the_volume_service_level_forces_replacement` |  | Constant |
| `volume_must_be_nfsv3_with_standard_network_features` |  | Constant |
| `documented_default_maximum_datastores` |  | Passthrough |

This module emits the relationship itself plus facts derived from the two identifiers it holds; it deliberately does **not** re-emit properties of either side, which belong to the module
that owns that side.

## Provider gotchas

- **Every argument is force-new, and there is no update operation** — the provider's schema omits `update` from the
  `timeouts` block entirely. An attachment is created or destroyed, never modified.
- **Changing any argument detaches and reattaches the datastore.** vSphere sees a datastore disappear and reappear, so
  anything running from it is affected — a "rename" is not cosmetic here.
- **The volume must use NFS.** An SMB volume cannot serve as a vSphere datastore, and the failure is at apply.
- **The volume must be in a delegated subnet the cluster can reach**, and in the same region as the private cloud. Both
  are properties of the volume, so both fail at apply with an error that points at this attachment rather than at the
  volume.
- **The attachment is per cluster.** Several clusters needing the same datastore means several attachments.
- **The resource type supports no `tags`.**
- **A destroy detaches the datastore, and Terraform cannot see what runs on it.** vSphere inventory is not an Azure
  resource, so a plan removing this attachment looks identical to any other removal.
- **Resizing the volume does not involve this resource at all** — capacity is the volume's property.
- **`lifecycle` is not valid inside a `module` block**, so a caller cannot add `ignore_changes`.

## Design decisions

- **The module validates the ID SHAPES but neither side's STATE, and says so explicitly.** The volume's protocol, subnet
  delegation and region are all properties of a resource this module only holds an ID for — none is knowable from inside
  it. Listing them as apply-time failures, with the note that a failure here is usually a statement about the volume, is
  more useful than a check that cannot exist.
- **The prerequisites are written as a checklist of the volume's properties** rather than as a general caution, because
  that is the list someone debugging a failed apply needs.
- **The cost framing leads the design intent.** A datastore attachment is the cheap answer to a storage shortage on an
  estate that has enough compute, and that is the reason a platform team reaches for this module — more than any
  technical property of the resource.
- **The per-cluster granularity is stated twice** — in the design intent and in the gotchas — because assuming it is
  per-private-cloud leads to a datastore that is mysteriously missing from some clusters.
- **The two-provider RBAC requirement is called out as the family's most likely partial-permission failure.** This is the
  only module here spanning `Microsoft.AVS` and `Microsoft.NetApp`, and a role scoped to one of them fails in a way that
  does not name the cause.
- **The evacuate-before-destroy warning is documented as unenforceable.** vSphere inventory is invisible to the azurerm
  provider, so the honest framing is that the plan will not help and the check is a human one — the same position taken
  in the cluster module.
- **No property of either side is re-emitted** — only facts derivable from the identifiers this module holds. A relationship record has no facts of its own worth surfacing, and
  re-emitting the volume's or the cluster's properties would duplicate what their own modules already provide.
- **No `tags` variable**, because the resource type supports none — rather than accepting one and silently dropping it.
- Per this module suite's single-primary-resource convention, the keystone resource is named `this`. All argument and
  force-new facts are confirmed against the live provider schema and its documentation.
