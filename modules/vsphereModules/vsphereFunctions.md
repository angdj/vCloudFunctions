# vsphereFunctions.psm1 — Function Examples

Reusable vSphere and PowerCLI functions for folder paths, datastore tags, SPBM storage policies, host/VDS migrations, and VLAN trunk port group workflows.

## Importing the Module

```powershell
# Automatically imports commonFunctions.psm1
Import-Module ".\modules\vsphereModules\vsphereFunctions.psm1"
```

---

## Folder & Inventory Helpers

### `GetFolderPath`

Returns the inventory path of a vSphere folder, optionally including the parent Datacenter name.

**Parameters**
* `-folder` *(Mandatory, `FolderImpl`)* — Target vSphere folder object.
* `-withDC` *(Optional, `boolean`, default `$false`)* — Prepends the Datacenter name to the returned path.

**Examples**

```powershell
# Get folder path relative to the Datacenter root
$folder = Get-Folder -Name "Production" -Server "vc-src.corp.local"
GetFolderPath -folder $folder
```

```powershell
# Get full folder path including the Datacenter name
$folder = Get-Folder -Name "Production" -Server "vc-src.corp.local"
GetFolderPath -folder $folder -withDC $true
```

### `GetFolderDC`

Returns the `Datacenter` object containing the given vSphere folder.

**Parameters**
* `-folder` *(Mandatory, `FolderImpl`)* — Target vSphere folder object.

**Examples**

```powershell
# Resolve the parent Datacenter for a nested Host/Cluster folder
$hostFolder = Get-Folder -Name "Compute-Clusters" -Type HostAndCluster -Server "vc-dst.corp.local"
GetFolderDC -folder $hostFolder
```

### `ProtectedGetFolderParent` & `ProtectedGetFullPath`

Internal recursive helpers used by `GetFolderDC` and `GetFolderPath`.

**Examples**

```powershell
# Retrieve the immediate parent folder of a child folder
$childFolder = Get-Folder -Name "Tier1" -Server "vc-src.corp.local"
ProtectedGetFolderParent -childFolder $childFolder

# Build the trailing-slash folder path including the Datacenter prefix
ProtectedGetFullPath -folder $childFolder -withDC $true
```

---

## Tags & SPBM Storage Policies

### `ExportClusterStorageTagAssignments` & `ExportDSTagAssignments`

Exports datastore (and datastore cluster) tag assignments into serializable PowerShell objects.

**Parameters (`ExportClusterStorageTagAssignments`)**
* `-Cluster` *(Mandatory)* — Cluster or VMHost collection.
* `-NoLocalDatastore` *(Optional, `boolean`, default `$false`)* — Excludes datastores without multi-host access.

**Parameters (`ExportDSTagAssignments`)**
* `-Datastore` *(Mandatory)* — Single Datastore or DatastoreCluster object.

**Examples**

```powershell
# Export tag assignments for all shared datastores in a cluster
$cluster = Get-Cluster -Name "Cluster01" -Server "vc-src.corp.local"
$tagExports = ExportClusterStorageTagAssignments -Cluster $cluster -NoLocalDatastore $true
```

```powershell
# Export tag assignments for a single datastore
$ds = Get-Datastore -Name "DS-Gold-01" -Server "vc-src.corp.local"
$dsTagExport = ExportDSTagAssignments -Datastore $ds
```

### `RecreateTagCategoriesFromTagAssignmentsExports`, `RecreateTagsFromTagAssignmentsExports`, & `AssignTagsToDSFromExport`

Recreates tag categories, tags, and datastore tag assignments on a destination vCenter from exported objects.

**Parameters (`RecreateTagCategoriesFromTagAssignmentsExports`)**
* `-VIServer` *(Mandatory)* — Destination vCenter server name.
* `-TagAssignmentExports` *(Mandatory)* — Exported tag assignment objects.
* `-IgnoreEntityTypes` *(Optional, `boolean`, default `$true`)* — When `$false`, preserves the original category entity types.

**Examples**

```powershell
# Recreate categories (ignoring entity type restrictions), tags, and datastore assignments on destination vCenter
RecreateTagCategoriesFromTagAssignmentsExports -VIServer "vc-dst.corp.local" -TagAssignmentExports $tagExports
RecreateTagsFromTagAssignmentsExports -VIServer "vc-dst.corp.local" -TagAssignmentExports $tagExports
AssignTagsToDSFromExport -VIServer "vc-dst.corp.local" -TagAssignmentExports $tagExports
```

```powershell
# Recreate tag categories while preserving original EntityType restrictions
RecreateTagCategoriesFromTagAssignmentsExports -VIServer "vc-dst.corp.local" -TagAssignmentExports $tagExports -IgnoreEntityTypes $false
```

### `GetDSColAssociatedStoragePolicies`, `ExportSpbmStoragePolicy`, & `RecreateSpbmStoragePolicyFromExport`

Discovers, exports, and recreates tag-based SPBM storage policies across vCenters.

**Examples**

```powershell
# Find and export storage policies associated with a set of datastores
$dsCol = Get-Cluster -Name "Cluster01" -Server "vc-src.corp.local" | Get-Datastore
$policies = GetDSColAssociatedStoragePolicies -DSCol $dsCol
$policyExports = foreach ($sp in $policies) {
    ExportSpbmStoragePolicy -SPBMStoragePolicy $sp
}

# Recreate exported storage policies on the destination vCenter
RecreateSpbmStoragePolicyFromExport -VIServer "vc-dst.corp.local" -StoragePolicyExports $policyExports
```

### `SetStoragePolicyOnVM`, `ExportSpbmVMConfig`, & `SetSpbmVMConfigFromExport`

Applies or migrates VM and virtual hard disk SPBM storage policy configurations.

**Examples**

```powershell
# Assign a single SPBM storage policy to a VM and all of its hard disks
SetStoragePolicyOnVM -VM "WebApp-01" -StoragePolicy "StoragePolicy-SSD" -VIServer "vc-dst.corp.local"
```

```powershell
# Export per-VM and per-disk SPBM configuration from source and apply it on destination
$vm = Get-VM -Name "DB-01" -Server "vc-src.corp.local"
$vmSpExport = ExportSpbmVMConfig -VM $vm

SetSpbmVMConfigFromExport -VIServer "vc-dst.corp.local" -ConfigExport $vmSpExport
```

---

## Host & VDS Migration

### `MigrateVMHostToAnotherVCenter`

Adds one or more ESXi hosts asynchronously into a target cluster on a destination vCenter.

**Parameters**
* `-VMHostNames` *(Mandatory, `string[]`)* — ESXi host FQDNs or IP addresses.
* `-DestinationVC` *(Mandatory, `string`)* — Destination vCenter server name.
* `-DestinationClusterName` *(Mandatory, `string`)* — Target cluster name on the destination vCenter.
* `-RootCredential` *(Mandatory, `PSCredential`)* — ESXi host management credentials.

**Examples**

```powershell
# Migrate multiple ESXi hosts into a destination cluster
$cred = Get-Credential -UserName "root" -Message "ESXi host credentials"
MigrateVMHostToAnotherVCenter `
    -VMHostNames @("esxi01.corp.local", "esxi02.corp.local") `
    -DestinationVC "vc-dst.corp.local" `
    -DestinationClusterName "Cluster01" `
    -RootCredential $cred
```

### `AddVMHostsToDestinationVDS`

Wrapper around `Add-VDSwitchVMHost` for adding hosts to a Distributed Switch.

**Examples**

```powershell
$hosts = Get-VMHost -Location (Get-Cluster -Name "Cluster01" -Server "vc-dst.corp.local")
$vds = Get-VDSwitch -Name "VDS-Prod" -Server "vc-dst.corp.local"
AddVMHostsToDestinationVDS -VMHosts $hosts -DestinationVDS $vds
```

### `MigrateHostToVDS`

Migrates ESXi hosts, physical uplinks (`vmnic`), VMkernel adapters (`vmk`), and optionally VM network adapters onto a destination VDS.

> **Note:** `-VmkernelNames` and `-PGNames` must be passed in matching positional order.

**Parameters**
* `-VMHosts` *(Mandatory, `PSObject[]`)* — Destination ESXi host objects.
* `-NetworkAdapters` *(Optional, `PSObject[]`)* — VM network adapters to reconnect to destination port groups.
* `-DestinationVDS` *(Mandatory, `PSObject`)* — Target VDS object.
* `-VmnicNames` *(Mandatory, `string[]`)* — Physical NIC names (requires at least 2 uplinks per host).
* `-VmkernelNames` *(Mandatory, `string[]`)* — VMkernel adapter names in order matching `-PGNames`.
* `-PGNames` *(Mandatory, `string[]`)* — Destination port group names in order matching `-VmkernelNames`.

**Examples**

```powershell
# Migrate host uplinks and VMkernel interfaces (without VM network adapters)
$dstHosts = Get-VMHost -Location (Get-Cluster -Name "Cluster01" -Server "vc-dst.corp.local")
$dstVds = Get-VDSwitch -Name "VDS-Prod" -Server "vc-dst.corp.local"

MigrateHostToVDS `
    -VMHosts $dstHosts `
    -DestinationVDS $dstVds `
    -VmnicNames @("vmnic0", "vmnic1") `
    -VmkernelNames @("vmk0", "vmk1") `
    -PGNames @("DVPG-Mgmt", "DVPG-vMotion")
```

```powershell
# Migrate host uplinks, VMkernel interfaces, and VM network adapters together
$vmAdapters = Get-VM -Location (Get-Cluster -Name "Cluster01" -Server "vc-src.corp.local") | Get-NetworkAdapter

MigrateHostToVDS `
    -VMHosts $dstHosts `
    -NetworkAdapters $vmAdapters `
    -DestinationVDS $dstVds `
    -VmnicNames @("vmnic2", "vmnic3") `
    -VmkernelNames @("vmk2") `
    -PGNames @("DVPG-NFS")
```

---

## Trunk Port Group Helpers

### `IsDVPGInTrunkMode`, `CreatePlaceholderPGForTrunk`, `ConvertPlaceholderPGToTrunk`, & `FinalizePlaceholderPG`

Helper workflow for migrating VLAN trunk-backed Distributed Port Groups when vCloud Director requires a non-trunk port group during External Network creation.

**Parameters (`CreatePlaceholderPGForTrunk`)**
* `-SourceDVPG` *(Mandatory)* — Source trunk-configured Distributed Port Group.
* `-PlaceholderName` *(Optional, default `PlaceHolder_<SourceDVPG.Name>`)* — Custom placeholder port group name.
* `-PlaceHolderVLId` *(Optional, `int`, default first start VLAN ID of source range)* — Temporary access VLAN ID.

**Parameters (`FinalizePlaceholderPG`)**
* `-PlaceholderDVPG` *(Mandatory)* — Placeholder Distributed Port Group object.
* `-NewName` *(Optional, default strips `PlaceHolder_` prefix)* — Final name for the port group after removing the old one.

**Examples**

```powershell
# Check if a port group is in trunk mode and run the full placeholder workflow with defaults
$dvpg = Get-VDPortgroup -Name "DVPG-Trunk-01" -Server "vc-dst.corp.local"
if (IsDVPGInTrunkMode -DVPG $dvpg) {
    $placeholder = CreatePlaceholderPGForTrunk -SourceDVPG $dvpg
    # ... create vCloud External Network referencing $placeholder ...
    $placeholder = ConvertPlaceholderPGToTrunk -PlaceholderDVPG $placeholder
    FinalizePlaceholderPG -PlaceholderDVPG $placeholder
}
```

```powershell
# Create a placeholder port group with an explicit name and temporary VLAN ID, then rename on finalize
$placeholder = CreatePlaceholderPGForTrunk -SourceDVPG $dvpg -PlaceholderName "TMP_Trunk01" -PlaceHolderVLId 100
$placeholder = ConvertPlaceholderPGToTrunk -PlaceholderDVPG $placeholder
FinalizePlaceholderPG -PlaceholderDVPG $placeholder -NewName "DVPG-Trunk-01"
```

---

## VM Disk Helpers

### `GetVMHDKeyFromHDName` & `GetVMHDIdFromDiskSpbmConfig`

Resolves VM virtual disk device keys and SPBM disk instance IDs.

**Examples**

```powershell
# Get the vSphere device key for "Hard disk 1" on a VM
$vm = Get-VM -Name "App-01" -Server "vc-src.corp.local"
GetVMHDKeyFromHDName -VM $vm -HDName "Hard disk 1"
```

```powershell
# Extract the disk instance ID from a HardDisk SPBM configuration object
$diskSpbm = Get-SpbmEntityConfiguration -HardDisk ($vm | Get-HardDisk | Select-Object -First 1)
GetVMHDIdFromDiskSpbmConfig -DiskSpbmConfig $diskSpbm
```
