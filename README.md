# vCloudFunctions

PowerShell / PowerCLI scripts and modules for migrating and managing VMware vSphere and vCloud Director (vCD) environments.

## Prerequisites

* VMware PowerCLI (with vSphere and vCloud modules)
* Active PowerCLI connections (`Connect-VIServer` and/or `Connect-CIServer`) to the relevant source and destination servers before running the scripts

## High-Level Scripts

| Script | Description |
| --- | --- |
| [`checkVDSMigration.ps1`](checkVDSMigration.ps1) | Pre-migration check that detects name, key, and UUID collisions on a destination vCenter for specified vSphere Distributed Switches (VDS) and their distributed port groups. Optionally exports findings to a file. |
| [`ClusterMigrationOchestration.ps1`](ClusterMigrationOchestration.ps1) | Interactive orchestration script to migrate a cluster between vCenters: recreates the cluster (including HA/DRS settings), moves ESXi hosts, exports/imports VDS configurations, and migrates physical uplinks, VMkernel adapters, and VM network adapters. |
| [`copyDatastoreTagsAndStoragePolicies.ps1`](copyDatastoreTagsAndStoragePolicies.ps1) | Migrates datastore tag categories, tags, tag assignments, SPBM storage policies, and VM/disk storage policy configurations for a cluster or host list. Supports `ExportToFileOnly`, `ImportFromFileOnly`, `Full`, and `NoFileMigration` modes. |
| [`copyExternalNetworksByName.ps1`](copyExternalNetworksByName.ps1) | Copies named vCloud Director External Networks between source and destination vCD/vCenter pairs, including optional handling for VLAN trunk-backed port groups via placeholder port groups. |
| [`copyOrgByName.ps1`](copyOrgByName.ps1) | Copies a vCloud Director Organization (name, full name, description, and settings) from a source vCD to a destination vCD. |
| [`copyOrgVDCsByName.ps1`](copyOrgVDCsByName.ps1) | Copies one or more Organization vDCs (allocation model, compute capacity, quotas, provisioning flags, and storage profiles) to a target Organization and Provider vDC on the destination vCD. |
| [`copyOrgVDCNetworksByOvDCName.ps1`](copyOrgVDCNetworksByOvDCName.ps1) | Copies direct-connected Organization vDC networks from a source Org vDC to the matching destination Org vDC. |
| [`copyVAppAndVMMetadata.ps1`](copyVAppAndVMMetadata.ps1) | Copies vCloud Director metadata for specified vApps and their child VMs from a source vCD to a destination vCD. |
| [`listExternalNetworksFromVDSs.ps1`](listExternalNetworksFromVDSs.ps1) | Lists vCloud Director External Networks backed by distributed port groups belonging to one or more specified VDSs. |

## Base Modules

The high-level scripts automatically import their required base modules from the `modules/` directory:

### [`modules/common/commonFunctions.psm1`](modules/common/commonFunctions.psm1) ([Examples](modules/common/commonFunctions.md))
Shared parsing utilities used across the vSphere and vCloud modules:
* `GetServerFromUid` — Extracts the server name from a PowerCLI object's `Uid` property.
* `GetServerFromUrl` — Extracts the server hostname from a URL string.

### [`modules/vsphereModules/vsphereFunctions.psm1`](modules/vsphereModules/vsphereFunctions.psm1) ([Examples](modules/vsphereModules/vsphereFunctions.md))
Core vSphere and PowerCLI helper functions (depends on `commonFunctions.psm1`):
* **Folder & Inventory Helpers**: `ProtectedGetFolderParent`, `ProtectedGetFullPath`, `GetFolderDC`, `GetFolderPath`
* **Tags & SPBM Storage Policies**: `SetStoragePolicyOnVM`, `ExportSpbmVMConfig`, `SetSpbmVMConfigFromExport`, `ExportClusterStorageTagAssignments`, `ExportDSTagAssignments`, `RecreateTagCategoriesFromTagAssignmentsExports`, `RecreateTagsFromTagAssignmentsExports`, `AssignTagsToDSFromExport`, `GetDSColAssociatedStoragePolicies`, `ExportSpbmStoragePolicy`, `RecreateSpbmStoragePolicyFromExport`, `GetVMHDKeyFromHDName`, `GetVMHDIdFromDiskSpbmConfig`
* **Host & VDS Migration**: `MigrateVMHostToAnotherVCenter`, `AddVMHostsToDestinationVDS`, `MigrateHostToVDS`
* **Trunk Port Group Helpers**: `IsDVPGInTrunkMode`, `CreatePlaceholderPGForTrunk`, `ConvertPlaceholderPGToTrunk`, `FinalizePlaceholderPG`

### [`modules/vcloudModules/vcloudFunctions.psm1`](modules/vcloudModules/vcloudFunctions.psm1) ([Examples](modules/vcloudModules/vcloudFunctions.md))
Core vCloud Director API and PowerCLI helper functions (depends on `commonFunctions.psm1` and `vsphereFunctions.psm1`):
* **Admin & Lookup Helpers**: `GetCIServerAdminFromServerName`, `GetCIServerAdminExtensionFromServerName`, `GetOrgVDCAvailableNetworksFromOrgVDC`, `GetDVPGMoRefValueFromOrgVDCNetwork`, `GetCIVMIdStringFromCIVM`, `GetVIVMFromCIVMBById`, `GetDVPGFromExternalNetwork`, `ListExternalNetworksFromPGCollection`, `GetCIVMHardDisks`, `GetCIVMHardDiskInstanceIdFromVIVMHardDiskName`
* **External Networks**: `CreateVCloudExternalNetwork`, `CopyVCloudExternalNetwork`
* **Organizations, Provider vDCs & Org vDCs**: `CopyOrg`, `CreateProviderVDC`, `PrepareCIHost`, `CreateOrgVDC`, `CopyOrgVDC`, `CreateOrgVDCNetwork`, `CopyOrgVDCNetworkFromReferenceOrgVdc`, `RemoveOrgVDCNetworks`
* **vApps, VMs & Networking**: `ExportVAppToJSON`, `ImportVAppFromJSON`, `ImportVAppFromJSONVAppExists`, `ImportVMIntoVApp`, `CopyVAppNetworks`, `NewVAppNetworkFromOvDCNetwork`, `SetCIVMNetworkConnection`, `CopyCIVMNetworkConnections`
* **Metadata & Troubleshooting**: `GetObjectMetadata`, `CopyObjectMetadata`, `RemoveCIVMFromCIInventory`

> **PowerCLI `VimObjectRef` / `VimObjectRef1`:** some PowerCLI builds declare vCloud object references as `VMware.VimAutomation.Cloud.Views.VimObjectRef1` (and `VMWProviderVdcParams.ResourcePoolRefs` as `VimObjectRef1[]` instead of a `VimObjectRefs` container). `vcloudFunctions.psm1` now detects this at run time, by reading the type the property declares, and works on either kind of build. The former `vcloudFunctions-bug.psm1` fork has been removed. Its only meaningful differences from the main module were these type names. Everything else it changed was leftover debug code and regressions.
>
> **Breaking change:** `CreateProviderVDC -DefaultUser/-DefaultPassword` is now `-DefaultCredential [PSCredential]`, and `PrepareCIHost -Username/-Password` is now `-Credential [PSCredential]`.
>
> **Copy scripts are re-runnable:** the `copy*ByName.ps1` scripts skip any Organization, Org vDC, Org vDC network or External Network that already exists on the destination. `copyVAppAndVMMetadata.ps1` skips any vApp or VM that is missing on the destination.
