# ☁️ Azure **VMware Solution NetApp Volume Attachment** Terraform Module

> Attaches an Azure NetApp Files volume to an AVS cluster as an external NFS datastore — capacity without buying hosts (`azurerm_vmware_netapp_volume_attachment`). Targets `hashicorp/azurerm ~> 4.0`.

[![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.12.0-7B42BC?logo=terraform)](https://developer.hashicorp.com/terraform)
[![Provider](https://img.shields.io/badge/azurerm-~%3E%204.0-0078D4?logo=microsoftazure)](https://registry.terraform.io/providers/hashicorp/azurerm/latest)
[![Module](https://img.shields.io/badge/module-v1.0.0-1F6FEB)](https://github.com/microsoftexpert/terraform-azurerm-vmware-netapp-volume-attachment)
[![Type](https://img.shields.io/badge/type-standalone-8957E5)](https://github.com/microsoftexpert/terraform-azurerm-vmware-netapp-volume-attachment)
[![Resources](https://img.shields.io/badge/1%20resource%20%2F%201%20block-2E7D32)](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/vmware_netapp_volume_attachment)
[![Span](https://img.shields.io/badge/spans%20two%20resource%20providers-004578)](#-required-azure-rbac-roles--permissions)

## 🧩 Overview

- 🔗 **The cross-service join** — the only module in this family reaching outside `Microsoft.AVS`. Three inputs, and nothing else.
- 💰 **Its value is a cost one.** Adding a datastore is dramatically cheaper than adding hosts, so this is the answer when the estate is short on **storage** but not on **compute**.
- 🎯 **The attachment is per cluster**, not per private cloud. A datastore several clusters need is several attachments against the same volume.
- ⚠️ **The volume has prerequisites this module cannot check** — NFS protocol, a delegated subnet the cluster can reach, the same region. All fail at apply.
- 🔑 **Two resource providers, two grants.** This is the family's most likely partial-permission failure.
- 🔒 **Every argument is force-new, and there is no update operation** — the schema omits `update` entirely. Even a rename detaches and reattaches.
- 🕳️ A destroy detaches the datastore, and **vSphere inventory is invisible to Terraform.** Migrate first; no plan can check it.

> 💡 **Why it matters:** A relationship record with three inputs has almost no surface of its own — so everything that goes wrong here is a statement about one of the two things it references. The module's job is to say clearly which prerequisites belong to the volume, because that is where a failed apply nearly always points.

## ❤️ Support this project

If this module saves you time, please consider supporting its continued development:

- ⭐ **Star** the repository on GitHub.
- 🤝 Connect on **LinkedIn**: [linkedin.com/in/microsoftexpert](https://linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee**: [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

---

## 🗺️ Where this fits in the family

```mermaid
flowchart LR
  rg["terraform-azurerm-resource-group"]
  pc["terraform-azurerm-vmware-private-cloud: the ANCHOR. Bare-metal hosts, vSphere plus NSX-T plus vSAN, under Microsoft.AVS."]
  cl["terraform-azurerm-vmware-cluster: additional hosts. cluster_node_count is the ONLY mutable field in the family."]
  era["terraform-azurerm-vmware-express-route-authorization: mints a BEARER KEY. The family's one unavoidable secret output."]
  nva["terraform-azurerm-vmware-netapp-volume-attachment: an NFS datastore. Cheaper than buying hosts."]
  mgmt["the private cloud's own MANAGEMENT CLUSTER is an INLINE BLOCK on the private cloud, NOT an instance of the cluster module"]
  circuit["the ExpressRoute CIRCUIT is provisioned WITH the private cloud and returned as its computed circuit output. Not created by any module here."]
  gw["azurerm_virtual_network_gateway_connection in the CONSUMING network: takes the key as authorization_key. Deliberately out of scope, and often another subscription."]
  naf["the Azure NetApp Files VOLUME: must be NFS, in a DELEGATED subnet the cluster can reach, SAME REGION. None of it checkable from inside the attachment."]
  vsphere["EVERYTHING INSIDE vSPHERE is invisible to the azurerm provider: virtual machines, resource pools, NSX-T segments, datastore mount state. That is why several destroy warnings here cannot be enforced by a plan."]
  onprem["and network_subnet_cidr must not overlap ANY VNet in the subscription NOR anything ON-PREMISES. Azure cannot check the on-premises half."]

  rg -->|"resource_group_name, location"| pc
  pc -->|"id as vmware_cloud_id"| cl
  pc -->|"id as private_cloud_id"| era
  cl -->|"id as vmware_cluster_id"| nva
  naf -->|"id as netapp_volume_id"| nva
  mgmt -->|"not the cluster module"| pc
  circuit -->|"computed, comes with the estate"| pc
  era -->|"SENSITIVE key, pass it DIRECTLY, never re-export"| gw
  onprem -->|"address planning"| pc
  vsphere -->|"unenforceable warnings"| cl
  vsphere -->|"unenforceable warnings"| nva

  classDef me fill:#0078D4,stroke:#004578,color:#fff;
  classDef keystone fill:#004578,stroke:#001f3f,color:#fff;
  classDef sib fill:#eef2f7,stroke:#b8c4d0,color:#1b1b1b;
  class pc keystone;
  class cl,era,nva me;
  class rg,mgmt,circuit,gw,naf,vsphere,onprem sib;
```

## 🧬 What this module builds

```mermaid
flowchart TB
  what["THE CROSS-SERVICE JOIN, and the only module in this family that reaches outside Microsoft.AVS"]
  ids["it takes ONE id from the AVS side and ONE from Microsoft.NetApp, and creates the relationship between them. It has THREE inputs and nothing else."]
  cost["ITS PRACTICAL VALUE IS A COST ONE: adding a datastore is DRAMATICALLY CHEAPER than adding hosts, so it is the answer to the estate being out of STORAGE but not out of COMPUTE"]
  contrast["scaling cluster_node_count buys BOTH compute and storage, whether you need both or not"]
  percluster["THE ATTACHMENT IS PER CLUSTER, not per private cloud. A datastore several clusters need is SEVERAL ATTACHMENTS against the same volume."]
  vol["AND THE VOLUME HAS REAL PREREQUISITES THIS MODULE CANNOT CHECK, each of which fails at APPLY rather than at plan"]
  nfs["it must use the NFS protocol: an SMB volume CANNOT be a vSphere datastore"]
  subnet["it must sit in a DELEGATED SUBNET the AVS cluster can reach"]
  region["it must be in the SAME REGION as the private cloud"]
  whose["all three are properties of the VOLUME, owned by the volume's own module. So a failure here is almost always a statement about the VOLUME, not about the attachment."]
  rbac["and this is the family's most likely PARTIAL-PERMISSION failure: it spans TWO resource providers, so a role covering only one fails in a way that does not name the cause"]
  forcenew["every argument is FORCE-NEW, and the schema confirms it by omitting update from the timeouts block: there is NO update operation. An attachment is created or destroyed, never modified."]
  rename["so even a RENAME detaches and reattaches. vSPHERE SEES A DATASTORE DISAPPEAR AND REAPPEAR, so it is not cosmetic."]
  destroy["and a destroy DETACHES the datastore, while vSPHERE INVENTORY IS INVISIBLE to the azurerm provider: migrate or power off first, because NO PLAN CAN CHECK IT"]
  resize["note what does NOT involve this resource at all: RESIZING the volume. Capacity is the volume's property, and it changes without this attachment changing."]
  notags["no tags on this resource type"]
  this["terraform-azurerm-vmware-netapp-volume-attachment"]
  keystone["azurerm_vmware_netapp_volume_attachment.this"]

  what -->|"shape"| ids
  ids -->|"why use it"| cost
  cost -->|"versus"| contrast
  contrast -->|"choice"| this
  percluster -->|"granularity"| this
  vol -->|"one"| nfs
  nfs -->|"two"| subnet
  subnet -->|"three"| region
  region -->|"whose problem"| whose
  whose -->|"unvalidatable"| this
  rbac -->|"permissions"| this
  forcenew -->|"so"| rename
  rename -->|"and"| destroy
  destroy -->|"unenforceable"| this
  resize -->|"out of scope"| this
  notags -->|"tail"| this
  this -->|"attaches"| keystone

  classDef me fill:#0078D4,stroke:#004578,color:#fff;
  classDef keystone fill:#004578,stroke:#001f3f,color:#fff;
  classDef sib fill:#eef2f7,stroke:#b8c4d0,color:#1b1b1b;
  class this me;
  class keystone keystone;
  class what,ids,cost,contrast,percluster,vol,nfs,subnet,region,whose,rbac,forcenew,rename,destroy,resize,notags sib;
```

**Resource inventory**

| Resource | Count | Notes |
|---|---|---|
| `azurerm_vmware_netapp_volume_attachment.this` | 1 | The keystone. Every argument force-new; **no update operation**. No tags. |

## ✅ Provider / Versions

| Requirement | Value |
|---|---|
| Terraform | `>= 1.12.0` |
| `hashicorp/azurerm` | `~> 4.0` |
| Azure resource providers | **`Microsoft.AVS`** and **`Microsoft.NetApp`** |
| Provider block | **None in this module.** The caller configures `provider "azurerm"`, including the mandatory `features {}` block, and supplies authentication. |

**Schema notes that bite** — confirmed against the live provider schema and its documentation:

- **Every argument is force-new, and there is no update operation** — the provider's schema omits `update` from the `timeouts` block entirely. An attachment is created or destroyed, never modified.
- **Changing any argument detaches and reattaches the datastore.** vSphere sees it disappear and reappear, so a "rename" is not cosmetic.
- **The volume must use NFS.** An SMB volume cannot serve as a vSphere datastore.
- **The volume must be in a delegated subnet the cluster can reach**, and in the **same region** as the private cloud. Both are properties of the volume, so both fail at apply with an error pointing at this attachment rather than at the volume.
- **The attachment is per cluster.** Several clusters needing one datastore means several attachments.
- **Resizing the volume does not involve this resource at all** — capacity is the volume's property.
- **The resource type supports no `tags`.**
- **`lifecycle` is not valid inside a `module` block**, so a caller cannot add `ignore_changes`.

## 🔑 Required Azure RBAC Roles / Permissions

| Scope | Role / permission | Why |
|---|---|---|
| The AVS cluster | **Contributor**, or a custom role with `Microsoft.AVS/privateClouds/clusters/*` | The attachment is created against the cluster. |
| The NetApp volume | read on `Microsoft.NetApp/netAppAccounts/capacityPools/volumes` | The attachment references the volume. |

> ⚠️ **Two resource providers, two grants.** A role covering only `Microsoft.AVS/*` fails on the volume reference; one covering only `Microsoft.NetApp/*` fails before that. **This is the module in the family most likely to hit a partial-permission failure**, because it is the only one spanning services — and the resulting error does not name the missing namespace.

## Azure Prerequisites

- The **`Microsoft.AVS`** and **`Microsoft.NetApp`** resource providers registered on the subscription.
- An existing **AVS cluster** — `terraform-azurerm-vmware-cluster`.
- An existing **Azure NetApp Files volume** satisfying all of the following, **none of which this module can check**:
  - the **NFS** protocol — an SMB volume cannot be a vSphere datastore;
  - a **delegated subnet** the AVS cluster can reach;
  - the **same region** as the private cloud;
  - a capacity pool with room for it.
- Before a destroy: **workloads migrated or powered off**, because vSphere will see the datastore disappear.

## 📁 Module Structure

```
terraform-azurerm-vmware-netapp-volume-attachment/
├── providers.tf   # required_version + the pinned azurerm provider. No provider block.
├── variables.tf   # name, vmware_cluster_id, netapp_volume_id, timeouts (no update)
├── main.tf        # the keystone attachment
├── outputs.tf     # id, name, cluster id, volume id
├── README.md      # this document
├── SCOPE.md       # the cross-module contract
├── LICENSE        # MIT
└── .gitignore
```

## ⚙️ Quick Start

```hcl
provider "azurerm" {
  features {}
}

module "avs_datastore" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-vmware-netapp-volume-attachment.git?ref=v1.0.0"

  name              = "datastore-tier2"
  vmware_cluster_id = module.avs_clusters["workload"].id # a SPECIFIC cluster
  netapp_volume_id  = module.netapp_volume.id            # must be NFS, delegated subnet, same region
}
```

> ℹ️ The caller configures the provider, its authentication, and the mandatory `features {}` block. This module declares none of them.

> ⚠️ Three inputs, and two of them are references to things whose prerequisites this module cannot verify. See example 3.

## 🔌 Cross-Module Contract

**Consumes**

| Input | Type | Source module |
|---|---|---|
| `vmware_cluster_id` | `string` | `terraform-azurerm-vmware-cluster` → `id` |
| `netapp_volume_id` | `string` | the NetApp volume module → `id` — **must be an NFS volume in a delegated subnet** |
| `name` | `string` | caller decision — name it after the datastore's purpose |

**Emits**

| Output | Description | Consumed by |
|---|---|---|
| `id` | The attachment's Resource ID. | imports, review |
| `name` | The attachment's name. Force-new. | review |
| `vmware_cluster_id` | The cluster the datastore is attached to. Force-new. | review |
| `netapp_volume_id` | The volume providing the datastore. Force-new. | capacity and cost review |

This module emits the relationship itself plus facts derived from the two identifiers it holds; it deliberately does **not** re-emit properties of either side, which belong to the module that owns that side.

## 📚 Example Library

The examples below reference existing resources by ID or name rather than creating them; this module owns only
its own resource. Those references are declared inputs:

```hcl
variable "netapp_volume_archive_id" {
  description = "id of an existing netapp volume archive that these examples reference but do not create."
  type        = string
}

variable "netapp_volume_tier2_id" {
  description = "id of an existing netapp volume tier2 that these examples reference but do not create."
  type        = string
}

variable "vnet_subnet_ids" {
  description = "subnet ids of an existing vnet that these examples reference but do not create."
  type        = map(string)
}
```

<details><summary><strong>1 · 💰 A datastore instead of hosts</strong></summary>

```hcl
# ❌ Out of storage? Scaling buys compute you may not need.
module "avs_cluster" {
  cluster_node_count = 6 # was 4 — two more dedicated physical machines
}
```

```hcl
# ✅ Out of storage but not compute? Attach a datastore.
module "avs_datastore" {
  source            = "git::.../terraform-azurerm-vmware-netapp-volume-attachment.git?ref=v1.0.0"
  name              = "datastore-tier2"
  vmware_cluster_id = module.avs_cluster.id
  netapp_volume_id  = module.netapp_volume.id
}
```

> 💰 **This is the module's whole practical value.** Scaling `cluster_node_count` buys compute *and* storage together, at the price of dedicated physical machines. A NetApp datastore buys storage alone, for dramatically less.

> 💡 So the decision rule is simple: if vSAN is filling up but CPU and memory are fine, attach a datastore. If both are tight, scale the cluster.

> ℹ️ The attached capacity does not consume vSAN, so it does not count against the cluster's own storage.
</details>

<details><summary><strong>2 · 🎯 The attachment is per cluster</strong></summary>

```hcl
# One datastore, needed by two clusters = TWO attachments.
module "datastore_on_workload" {
  source            = "git::.../terraform-azurerm-vmware-netapp-volume-attachment.git?ref=v1.0.0"
  name              = "tier2-workload"
  vmware_cluster_id = module.avs_clusters["workload"].id
  netapp_volume_id  = module.netapp_volume.id
}

module "datastore_on_analytics" {
  source            = "git::.../terraform-azurerm-vmware-netapp-volume-attachment.git?ref=v1.0.0"
  name              = "tier2-analytics"
  vmware_cluster_id = module.avs_clusters["analytics"].id
  netapp_volume_id  = module.netapp_volume.id # the SAME volume
}
```

> ⚠️ **Not per private cloud.** Assuming otherwise produces a datastore that is mysteriously missing from some clusters — the attachment succeeded, just not where you expected.

> ℹ️ Both attachments can reference the same volume. It is the *relationship* that is per cluster, not the storage.

> 💡 This granularity is also the second reason clusters live in their own module rather than being `for_each` children of the private cloud: this resource needs a **specific** cluster's `id`.
</details>

<details><summary><strong>3 · ⚠️ The volume's prerequisites are not checkable here</strong></summary>

```text
The volume must:
  ✔ use the NFS protocol        — an SMB volume cannot be a vSphere datastore
  ✔ sit in a DELEGATED subnet   — one the AVS cluster can reach
  ✔ be in the SAME REGION       — as the private cloud
  ✔ live in a capacity pool with room for it

None of these is knowable from inside this module. All fail at APPLY.
```

> ⚠️ **All four are properties of the volume**, owned by the volume's own module — this one holds only an ID. So **a failure here is almost always a statement about the volume, not about the attachment.**

> 💡 That is worth internalising before debugging: the error message will point at this resource, and the fix will be somewhere else. Check the volume's protocol first, then its subnet delegation, then its region.

> ℹ️ The module deliberately does not attempt a validation for any of them. It cannot read another resource's attributes at plan time, and a check that guessed would be worse than none.

> ⚠️ The protocol one is the most common: NFS is required, and an SMB volume is a perfectly valid NetApp volume that simply cannot be a datastore.
</details>

<details><summary><strong>4 · 🔑 Two providers, two grants</strong></summary>

```hcl
# ✅ A custom role that works. All THREE actions are required -- Microsoft added the
# updateAVSDataStoreInfo requirement in October 2025, and a role without it fails at apply.
actions = [
  "Microsoft.AVS/privateClouds/clusters/datastores/write",
  "Microsoft.AVS/privateClouds/clusters/datastores/delete",
  "Microsoft.NetApp/netAppAccounts/capacityPools/volumes/read",
  "Microsoft.NetApp/netAppAccounts/capacityPools/volumes/updateAVSDataStoreInfo/action",
]
```

```hcl
# ❌ Fails on the volume reference.
actions = ["Microsoft.AVS/*"]
```

```hcl
# ❌ Fails before that.
actions = ["Microsoft.NetApp/*"]
```

> ⚠️ **This is the family's most likely partial-permission failure**, because it is the only module spanning two resource providers — and the error does not name the missing namespace.

> 💡 Worth checking first when an apply fails with an authorization error here, especially in an estate where the AVS and NetApp resources are managed by different teams with different role assignments.

> ⚠️ Read on the volume is **not** enough. Creating or deleting the datastore also requires `Microsoft.NetApp/netAppAccounts/capacityPools/volumes/updateAVSDataStoreInfo/action` on the volume — Microsoft added that requirement in October 2025. Built-in `Owner` / `Contributor` already carry it; custom roles must add it explicitly.
</details>

<details><summary><strong>5 · 🔒 Every argument is force-new — even the name</strong></summary>

```text
  # module.avs_datastore...this must be replaced
-/+ resource "azurerm_vmware_netapp_volume_attachment" "this" {
      ~ name = "datastore-tier2" -> "datastore-tier-2" # forces replacement
    }
```

> ⚠️ **A rename detaches and reattaches the datastore.** vSphere sees a datastore **disappear and reappear**, so anything running from it is affected — this is not a cosmetic change.

> 💡 **The schema confirms there is no update path**: the provider omits `update` from this resource's `timeouts` block entirely. An attachment is created or destroyed, never modified — so the module accepts only `create`, `read` and `delete` timeouts.

> ℹ️ Which means: name it after the datastore's **purpose** rather than after the volume, and get it right at creation. The volume ID already records which volume it is.
</details>

<details><summary><strong>6 · ⚠️ A destroy detaches — and Terraform cannot see what is running</strong></summary>

```text
# module.avs_datastore.azurerm_vmware_netapp_volume_attachment.this will be destroyed
```

> ⚠️ **vSphere sees the datastore disappear.** Migrate or power off anything running from it first.

> ⚠️ **And nothing in Terraform can check that.** vSphere inventory — virtual machines, their disks, which datastore they sit on — is not an Azure resource, so the azurerm provider has no visibility into it. **A plan removing this attachment looks identical to any other removal.**

> 💡 The check is a human one. This is stated as unenforceable rather than dressed up as something the module protects you from — the same position taken in the cluster module.

> ℹ️ The volume itself survives a destroy. Only the attachment is removed, so the data is intact and can be reattached.
</details>

<details><summary><strong>7 · Resizing the volume does not touch this module</strong></summary>

```hcl
# In the VOLUME's module — capacity is its property.
# FRAGMENT: only the argument that changes is shown; the full call is in the end-to-end example.
module "netapp_volume" {
  storage_quota_in_gb = 8192 # was 4096
}

# This module: unchanged. No plan diff at all.
module "avs_datastore" {
  netapp_volume_id = module.netapp_volume.id
}
```

> ℹ️ **Growing the datastore is a volume operation**, and it happens without this attachment changing. The relationship is to the volume, not to its size.

> 💡 Which is the other half of example 1's cost argument: not only is a datastore cheaper than hosts, it can be **grown** without touching the AVS estate at all. Scaling a cluster cannot.

> ⚠️ The capacity pool must have room. That is the volume module's concern.
</details>

<details><summary><strong>8 · Several datastores, keyed</strong></summary>

```hcl
locals {
  datastores = {
    tier2   = { volume = var.netapp_volume_tier2_id, cluster = "workload" }
    archive = { volume = var.netapp_volume_archive_id, cluster = "workload" }
  }
}

module "avs_datastores" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-vmware-netapp-volume-attachment.git?ref=v1.0.0"
  for_each = local.datastores

  name              = each.key
  vmware_cluster_id = module.avs_clusters[each.value.cluster].id
  netapp_volume_id  = each.value.volume
}
```

> 💡 Keyed by the datastore's purpose, which is also the name — so adding a third never re-indexes the others. That matters because **every** argument here is force-new (example 5).

> ℹ️ Different volumes can offer different NetApp service levels, which is how a tiered storage layout is built: a fast tier for active workloads, a cheaper one for archives.

> ⚠️ Each volume independently needs to meet the prerequisites in example 3.
</details>

<details><summary><strong>9 · No tags on this resource type</strong></summary>

```hcl
module "avs_datastore" {
  # tags = { ... } ❌ no such input — the resource type supports none
}
```

> ℹ️ **`azurerm_vmware_netapp_volume_attachment` supports no `tags`.** This module therefore has no `tags` variable, rather than accepting one and silently dropping it.

> 💡 Tag the **volume** and the **private cloud** instead — both support tags, and cost attribution belongs on the things that actually cost money. An attachment is free; the volume behind it is not.

> ℹ️ So the `name` is the only metadata this resource carries, which is why example 5 recommends naming it after the datastore's purpose.
</details>

<details><summary><strong>10 · Adopting an attachment that already exists</strong></summary>

```shell
terraform import 'module.avs_datastore.azurerm_vmware_netapp_volume_attachment.this' \
  '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-vmware-prod/providers/Microsoft.AVS/privateClouds/avs-prod/clusters/cluster-1/dataStores/datastore-tier2'
```

> ⚠️ **After importing, run a plan and expect it to be empty.** If it proposes a replacement, one of the three arguments does not match reality — **fix the configuration, never accept the plan**, because a replacement detaches the datastore from under running workloads (examples 5, 6).

> 💡 With only three arguments and all of them force-new, an import mismatch is easy to spot and easy to correct in the configuration.

> ℹ️ Note the ARM path runs through the **cluster**, not the private cloud — the structural confirmation that the attachment is per cluster (example 2).
</details>

<details><summary><strong>11 · What a review should assert</strong></summary>

```hcl
output "avs_datastores" {
  value = {
    for k, d in module.avs_datastores : k => {
      cluster = d.vmware_cluster_id # which cluster sees this datastore
      volume  = d.netapp_volume_id  # where the capacity and cost live
    }
  }
}
```

> 💡 **The review question is "which clusters can see which storage?"**, and these two identifiers answer it. A datastore attached to only one of three clusters is a common and easily-missed configuration (example 2).

> 💰 The volume ID is where cost attribution points. This attachment is free; the volume is not — so a capacity review reads the volume's module, not this one.

> ℹ️ The module re-emits no property of either side — those belong to the modules that own them. What it does emit is derived from the two identifiers it holds, and re-emitting the volume's or cluster's properties would duplicate what their own modules already provide.
</details>

<details><summary><strong>12 · 🏗️ End-to-end composition</strong></summary>

```hcl
provider "azurerm" {
  features {}
}

module "rg" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-resource-group.git?ref=v1.0.0"

  name     = "rg-vmware-prod"
  location = "eastus"
}

# 1 · The estate.
module "avs" {
  source                      = "git::https://github.com/microsoftexpert/terraform-azurerm-vmware-private-cloud.git?ref=v1.0.0"

  name                        = "avs-prod"
  resource_group_name         = module.rg.name
  location                    = module.rg.location

  sku_name                    = "av36p"
  management_cluster_size     = 3
  network_subnet_cidr         = "10.20.0.0/22"

  internet_connection_enabled = false

  tags                        = { workload = "vmware" } # tags live here — the attachment supports none
}

# 2 · A workload cluster.
module "avs_cluster" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-vmware-cluster.git?ref=v1.0.0"

  name            = "workload"
  vmware_cloud_id = module.avs.id

  sku_name           = "av36p"
  cluster_node_count = 4
}

# 3 · The NetApp volume. Its OWN module owns every prerequisite this attachment cannot check:
#     NFS protocol, a delegated subnet the cluster can reach, and the same region.
module "netapp_volume" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-netapp-volume.git?ref=v1.0.0"

  name                = "vol-avs-tier2"
  resource_group_name = module.rg.name
  location            = module.rg.location # SAME region as the private cloud
  account_name        = var.netapp_account_name
  pool_name           = var.netapp_pool_name
  volume_path         = "vol-avs-tier2"
  service_level       = "Premium"

  protocols           = ["NFSv3"]                     # ⚠️ NFS — an SMB volume cannot be a datastore
  subnet_id           = var.vnet_subnet_ids["netapp"] # ⚠️ must be DELEGATED
  storage_quota_in_gb = 4096                          # growable later without touching step 4

  tags = { workload = "vmware", tier = "2" } # cost attribution belongs here
}

# 4 · The attachment — this module. Three inputs, per CLUSTER.
module "avs_datastore" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-vmware-netapp-volume-attachment.git?ref=v1.0.0"

  name              = "datastore-tier2" # named for purpose; no tags on this type
  vmware_cluster_id = module.avs_cluster.id
  netapp_volume_id  = module.netapp_volume.id
}

output "avs_storage" {
  value = {
    # Which cluster sees which storage — the review question.
    cluster = module.avs_datastore.vmware_cluster_id
    volume  = module.avs_datastore.netapp_volume_id

    # Cost and capacity live on the volume, not the attachment.
    capacity_gb = module.netapp_volume.storage_quota_in_gb
  }
}
```

> 💰 What the composition gets right: storage is added as a **datastore** rather than as hosts, the volume is NFS in a delegated subnet in the estate's region, cost-attribution tags sit on the volume and the estate (the attachment supports none), and capacity can grow in step 3 without step 4 changing at all.

> ⚠️ **Every prerequisite that can fail lives in step 3, not step 4** — protocol, subnet delegation, region. A failure reported against the attachment is nearly always a statement about the volume (example 3).

> ⚠️ What no plan will tell you: whether the subnet is genuinely delegated, or **what is running on the datastore** when you later remove step 4 (example 6).
</details>

## 📥 Inputs

| Input | Type | Default | Notes |
|---|---|---|---|
| `name` | `string` | — | **Required.** Force-new — a rename detaches and reattaches. The only metadata this resource carries. |
| `vmware_cluster_id` | `string` | — | **Required.** Force-new. **Per cluster**, not per private cloud. |
| `netapp_volume_id` | `string` | — | **Required.** Force-new. ⚠️ Must be NFS, in a delegated subnet, same region — **none checkable here**. |
| `timeouts` | `object(...)` | `null` | `create` / `read` / `delete` — **no `update`**, because there is no update operation. |

> ℹ️ **No `tags` input** — the resource type supports none.

<details><summary><strong>Full schemas</strong></summary>

```hcl
variable "netapp_volume_id" {
  type = string
  # ⚠️ THE VOLUME HAS REAL PREREQUISITES THIS MODULE CANNOT CHECK, each failing at apply:
  #   * it must use the NFS protocol — an SMB volume cannot be a vSphere datastore;
  #   * it must sit in a DELEGATED subnet the AVS cluster can reach;
  #   * it must be in the SAME REGION as the private cloud;
  #   * its service level and size are fixed properties of the volume, not of this attachment.
  # 💡 The volume's own module owns all of that. A failure here is almost always a statement about
  #    the volume rather than about the attachment.
}

variable "timeouts" {
  type = object({
    create = optional(string)
    read   = optional(string)
    delete = optional(string)
  })
  default = null
  # ℹ️ No `update` key — the resource has no update operation, and the provider's schema omits it.
  # ⚠️ A destroy DETACHES the datastore. vSphere sees it disappear, so migrate or power off first.
  #    Nothing in Terraform can check that: vSphere inventory is not visible to the azurerm provider.
}
```
</details>

## 🧾 Outputs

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

> 🔒 Nothing sensitive is accepted or emitted. This module carries three identifiers and nothing else.

## 🧠 Architecture Notes

- **A relationship record has almost no surface of its own**, so the documentation is arranged around the two things it references. Everything that can fail here is a property of the cluster or the volume, and saying which is which is the module's main contribution.

- **The volume's prerequisites are listed as a checklist rather than a general caution**, because that is the list someone debugging a failed apply actually needs — and the error will point at this resource while the fix is elsewhere.

- **No validation is attempted for any of them.** The module cannot read another resource's attributes at plan time, so a check would have to guess. Naming the prerequisites and saying plainly that they fail at apply is more useful than a check that pretends to protect you.

- **The cost framing leads the design intent**, because it is why a platform team reaches for this module. Scaling a cluster buys compute and storage together at the price of dedicated hardware; a datastore buys storage alone, for dramatically less — and can be grown later without touching the AVS estate.

- **The per-cluster granularity is stated repeatedly**, because assuming it is per-private-cloud produces a datastore mysteriously absent from some clusters. It is also the second argument for clusters being their own module, since this resource needs a specific cluster's `id`.

- **The two-provider RBAC requirement is called out as the family's most likely partial-permission failure.** This is the only module spanning `Microsoft.AVS` and `Microsoft.NetApp`, and a role scoped to one fails in a way that does not name the cause — especially where the two services are managed by different teams.

- **The no-update finding is backed by structural evidence.** The provider omits `update` from the `timeouts` block entirely, so the module accepts only `create`, `read` and `delete` rather than offering a key that could never be used.

- **The rename-is-not-cosmetic point is stated explicitly**, because with every argument force-new, an innocuous-looking name correction detaches a datastore from running workloads.

- **The evacuate-before-destroy warning is documented as unenforceable**, the same position taken in the cluster module. vSphere inventory is not an Azure resource, so the honest framing is that the plan will not help.

- **No property of either side is re-emitted.** Everything emitted is derived from the identifiers this module already holds. Re-emitting the volume's or the cluster's properties would duplicate what their own modules already provide, and would imply this module knows things it does not.

- **No `tags` variable, because the resource type supports none.** The consequence is stated: cost attribution belongs on the volume and the estate, which do support tags and which are what actually cost money.

## 🧱 Design Principles

| Concern | Secure default (empty call) | Opt-out (caller must type it) |
|---|---|---|
| Unvalidatable prerequisites | listed explicitly, with ownership named — **not faked** with a check | — |
| Cost | the cheaper-than-hosts trade-off stated, with the decision rule | — |
| Granularity | per-cluster stated repeatedly, since the wrong assumption is silent | — |
| Least privilege | both namespaces documented, with the partial-failure mode named | — |
| Destroy safety | the vSphere blind spot stated as unenforceable | — |
| Rename safety | documented as a detach-and-reattach, not a cosmetic change | — |
| Unsupported fields | no `tags` input and no `update` timeout | — |
| Scope discipline | nothing emitted that belongs to the volume or the cluster | — |
| Secrets | none accepted, none emitted | — |

- Before applying: confirm the volume is NFS, in a delegated subnet, in the estate's region.
- Before applying: confirm the identity holds **both** `Microsoft.AVS/*` and read on the NetApp volume.
- Before choosing between this and a cluster scale-up: is it storage you need, or compute?
- Before renaming: understand it detaches and reattaches the datastore.
- Before a destroy: migrate or power off what runs on it. No plan will tell you to.

## 🚀 Runbook

```bash
terraform init -backend=false
terraform validate
terraform fmt -check
```

- Pin the source to a tag — `?ref=v1.0.0` — never a branch.
- Plan-only from here. A human applies from CI.
- ⚠️ **Every change is a replacement** — including a rename. Read the plan.
- ⚠️ **A destroy detaches the datastore.** Migrate workloads first; Terraform cannot see them.
- ℹ️ Growing the volume needs no change here (example 7).
- ℹ️ No `update` timeout is accepted, because there is no update operation.
- ℹ️ When an apply fails, check the **volume** first — protocol, then subnet delegation, then region.

## 🧪 Testing

`terraform validate` and `terraform fmt -check` are the offline gate. They confirm:

- the three required inputs are present and typed correctly;
- the `timeouts` value is an object of Go duration strings, with no `update` key because the provider defines no update operation - and note that passing one anyway is SILENTLY DISCARDED rather than refused, producing no error at `validate`, none at `plan`, and no trace in the resulting value;
- the module declares no `provider` block.

That is the whole offline surface. A relationship record with three string inputs has little to validate, and this module deliberately does not invent checks for the things that matter.

What only `plan` and `apply` exercise:

- whether the cluster and the volume exist;
- whether the volume uses **NFS**;
- whether the volume's subnet is **delegated** and reachable from the cluster;
- whether the volume is in the **same region** as the private cloud;
- whether the identity holds permissions in **both** resource providers.

What **no** Terraform command checks at any stage:

- **what is running on the datastore** when a destroy or a rename is planned — vSphere inventory is invisible to the provider;
- whether the datastore is attached to every cluster that needs it.

## 💬 Example Output

```text
Outputs:

id                = "/subscriptions/00000000-.../providers/Microsoft.AVS/privateClouds/avs-prod/clusters/workload/dataStores/datastore-tier2"
name              = "datastore-tier2"
netapp_volume_id  = "/subscriptions/00000000-.../netAppAccounts/na-prod/capacityPools/pool1/volumes/vol-avs-tier2"
vmware_cluster_id = "/subscriptions/00000000-.../providers/Microsoft.AVS/privateClouds/avs-prod/clusters/workload"
```

> ℹ️ Note the `id` path runs through the **cluster** — `.../clusters/workload/dataStores/...` — which is the structural confirmation that the attachment is per cluster, not per private cloud (example 2).

> 💰 The two IDs are the review answer: which cluster sees the storage, and which volume holds the cost.

## 🔍 Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| Apply fails referencing the volume | It is an SMB volume — NFS is required. | A volume-module problem (example 3). |
| Apply fails on connectivity | The volume's subnet is not delegated, or is unreachable from the cluster. | A volume/network problem (example 3). |
| Apply fails on region | The volume is in a different region from the private cloud. | Same region required (example 3). |
| Authorization error on apply | The role covers one resource provider but not both. | Grant `Microsoft.AVS/*` **and** read on the volume (example 4). |
| A rename proposed a replacement | Every argument is force-new. | Expected — and it detaches the datastore (example 5). |
| No `update` timeout accepted | The resource has no update operation. | Use `create` / `read` / `delete` (example 5). |
| Workloads lost their datastore | A destroy or a replacement detached it. | Migrate first; no plan warns (examples 5, 6). |
| The datastore is missing from some clusters | The attachment is per cluster. | One attachment per cluster (example 2). |
| Needed more datastore space | Capacity is the volume's property. | Grow the volume; no change here (example 7). |
| No `tags` input available | The resource type supports none. | Tag the volume and the private cloud (example 9). |
| An import produced a replacement plan | An argument does not match reality. | Fix the configuration, never accept the plan (example 10). |
| Bought hosts and only needed storage | Scaling buys both. | A datastore is the cheaper answer (example 1). |

## 🔗 Related Docs

- [`azurerm_vmware_netapp_volume_attachment`](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/vmware_netapp_volume_attachment) — provider documentation for this resource.
- [`azurerm_vmware_cluster`](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/vmware_cluster) — the cluster the datastore attaches to.
- [`azurerm_netapp_volume`](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/netapp_volume) — the volume, which owns every prerequisite this module cannot check.
- [Attach Azure NetApp Files datastores to AVS hosts](https://learn.microsoft.com/azure/azure-vmware/attach-azure-netapp-files-to-azure-vmware-solution-hosts) — what a datastore attachment does and requires.
- [Azure NetApp Files subnet delegation](https://learn.microsoft.com/azure/azure-netapp-files/azure-netapp-files-delegate-subnet) — the delegation requirement.
- Sibling modules in this family: `terraform-azurerm-vmware-private-cloud`, `terraform-azurerm-vmware-cluster`, `terraform-azurerm-vmware-express-route-authorization`.
- This module's [`SCOPE.md`](./SCOPE.md).

> 💙 *"Infrastructure as Code should be standardized, consistent, and secure."*
