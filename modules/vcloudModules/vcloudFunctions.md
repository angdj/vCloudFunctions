# vcloudFunctions.psm1 — Function Examples

Reusable vCloud Director (vCD) API and PowerCLI functions for managing External Networks, Organizations, Provider vDCs, Org vDCs, vApps, VMs, networking, and metadata.

## Importing the Module

```powershell
# Automatically imports commonFunctions.psm1 and vsphereFunctions.psm1
Import-Module ".\modules\vcloudModules\vcloudFunctions.psm1"
```

---

## Admin & Lookup Helpers

### `GetCIServerAdminFromServerName` & `GetCIServerAdminExtensionFromServerName`

Retrieves the vCD Admin and Admin Extension view objects for a connected CI server.

**Examples**

```powershell
# Get the vCD Admin view for vcd-server01
$vcdAdmin = GetCIServerAdminFromServerName -CIServer "vcd-server01.corp.local"

# Get the vCD Admin Extension view for vcd-server01
$vcdAdminExt = GetCIServerAdminExtensionFromServerName -CIServer "vcd-server01.corp.local"
```

### `GetOrgVDCAvailableNetworksFromOrgVDC` & `GetDVPGMoRefValueFromOrgVDCNetwork`

Inspects Org vDC networks and extracts the backing vSphere Distributed Port Group MoRef.

**Examples**

```powershell
# List all available networks on an Org vDC
$orgVdc = Get-OrgVDC -Name "OvDC01" -Server "vcd-server01.corp.local"
GetOrgVDCAvailableNetworksFromOrgVDC -Object $orgVdc

# Get the backing DVPG MoRef value from an Org vDC Network
$orgNet = Get-OrgVdcNetwork -Name "OvDC01_Net01" -Server "vcd-server01.corp.local"
GetDVPGMoRefValueFromOrgVDCNetwork -Object $orgNet
```

### `GetCIVMIdStringFromCIVM` & `GetVIVMFromCIVMBById`

Maps a vCloud Director VM (`CIVM`) to its backing vSphere VM (`VIVM`).

**Parameters (`GetVIVMFromCIVMBById`)**
* `-CIVM` *(Mandatory)* — vCloud VM object.
* `-VIServer` *(Optional, `string`)* — Target vCenter server name to query (avoids relying on default VI server connections).

**Examples**

```powershell
# Extract the UUID suffix from a vCloud VM
$ciVm = Get-CIVM -Name "Web01" -Server "vcd-server01.corp.local"
GetCIVMIdStringFromCIVM -CIVM $ciVm
```

```powershell
# Resolve the backing vSphere VM on a specific vCenter server
$viVm = GetVIVMFromCIVMBById -CIVM $ciVm -VIServer "vc-src.corp.local"
```

### `GetDVPGFromExternalNetwork` & `ListExternalNetworksFromPGCollection`

Maps between vCloud External Networks and vSphere Distributed Port Groups.

**Parameters (`ListExternalNetworksFromPGCollection`)**
* `-PGCollection` *(Mandatory)* — Collection of vSphere Distributed Port Group objects.
* `-CIServer` *(Mandatory, `string`)* — vCloud Director server name.
* `-FilterByVC` *(Optional, `boolean`, default `$true`)* — Filters External Networks to only those attached to the same vCenter as `-PGCollection`.

**Examples**

```powershell
# Get the backing vSphere DVPG for an External Network
$extNet = Get-ExternalNetwork -Name "Ext_VLAN100" -Server "vcd-server01.corp.local"
GetDVPGFromExternalNetwork -ExternalNetwork $extNet -VIServer "vc-src.corp.local"
```

```powershell
# List External Networks backed by port groups on a specific VDS (filtered by vCenter)
$pgs = Get-VDSwitch -Name "VDS-Prod" -Server "vc-src.corp.local" | Get-VDPortgroup
ListExternalNetworksFromPGCollection -PGCollection $pgs -CIServer "vcd-server01.corp.local"

# Same lookup without filtering by vCenter
ListExternalNetworksFromPGCollection -PGCollection $pgs -CIServer "vcd-server01.corp.local" -FilterByVC $false
```

### `GetCIVMHardDisks` & `GetCIVMHardDiskInstanceIdFromVIVMHardDiskName`

Inspects virtual disks on a vCloud VM and resolves disk instance IDs.

**Examples**

```powershell
$ciVm = Get-CIVM -Name "App01" -Server "vcd-server01.corp.local"
GetCIVMHardDisks -CIVM $ciVm

GetCIVMHardDiskInstanceIdFromVIVMHardDiskName -CIVM $ciVm -HardDiskName "Hard disk 1"
```

---

## External Networks

### `CreateVCloudExternalNetwork`

Creates a vCloud External Network backed by a vSphere Distributed Port Group with explicit IP scope parameters.

**Parameters**
* `-DestinationCI` *(Mandatory, `string`)* — Destination vCD server name.
* `-DestinationVI` *(Mandatory, `string`)* — Destination vCenter server name.
* `-PortGroupName` *(Mandatory, `string`)* — Backing DVPG name on `-DestinationVI`.
* `-ExternalNetworkName` *(Mandatory, `string`)* — Name for the new External Network.
* `-ExternalNetworkDescription` *(Optional, `string`, default `"None"`)* — Network description.
* `-ExternalNetworkIPScopeDNS1`, `-ExternalNetworkIPScopeDNS2`, `-ExternalNetworkIPScopeDNSSuffix` *(Optional, `string`)* — DNS settings.
* `-ExternalNetworkIPScopeGW`, `-ExternalNetworkIPScopeMask`, `-ExternalNetworkIPScopeStartAddress`, `-ExternalNetworkIPScopeEndAddress` *(Mandatory, `string`)* — IP scope gateway, netmask, and static pool range.

**Examples**

```powershell
# Create an External Network with full DNS and description settings
CreateVCloudExternalNetwork `
    -DestinationCI "vcd-dst.corp.local" `
    -DestinationVI "vc-dst.corp.local" `
    -PortGroupName "DVPG-VLAN100" `
    -ExternalNetworkName "Ext_VLAN100" `
    -ExternalNetworkDescription "Production VLAN 100" `
    -ExternalNetworkIPScopeDNS1 "192.168.0.201" `
    -ExternalNetworkIPScopeDNS2 "192.168.0.202" `
    -ExternalNetworkIPScopeDNSSuffix "corp.local" `
    -ExternalNetworkIPScopeGW "192.168.1.254" `
    -ExternalNetworkIPScopeMask "255.255.255.0" `
    -ExternalNetworkIPScopeStartAddress "192.168.1.10" `
    -ExternalNetworkIPScopeEndAddress "192.168.1.100"
```

```powershell
# Create an External Network with only mandatory IP scope parameters
CreateVCloudExternalNetwork `
    -DestinationCI "vcd-dst.corp.local" `
    -DestinationVI "vc-dst.corp.local" `
    -PortGroupName "DVPG-DMZ" `
    -ExternalNetworkName "Ext_DMZ" `
    -ExternalNetworkIPScopeGW "10.10.0.1" `
    -ExternalNetworkIPScopeMask "255.255.255.0" `
    -ExternalNetworkIPScopeStartAddress "10.10.0.50" `
    -ExternalNetworkIPScopeEndAddress "10.10.0.150"
```

### `CopyVCloudExternalNetwork`

Copies an existing non-trunk External Network (preserving IP scopes and backing port group name) to a destination vCD.

**Examples**

```powershell
# Copy an External Network keeping the original name and description
$refExtNet = Get-ExternalNetwork -Name "Ext_VLAN100" -Server "vcd-src.corp.local"
CopyVCloudExternalNetwork `
    -ReferenceExternalNetwork $refExtNet `
    -DestinationCI "vcd-dst.corp.local" `
    -SourceVI "vc-src.corp.local" `
    -DestinationVI "vc-dst.corp.local"
```

```powershell
# Copy an External Network while overriding its name and description
CopyVCloudExternalNetwork `
    -ReferenceExternalNetwork $refExtNet `
    -DestinationCI "vcd-dst.corp.local" `
    -SourceVI "vc-src.corp.local" `
    -DestinationVI "vc-dst.corp.local" `
    -ExternalNetworkName "Ext_VLAN100_New" `
    -ExternalNetworkDescription "Migrated VLAN 100 External Network"
```

---

## Organizations, Provider vDCs & Org vDCs

### `CopyOrg`

Copies an Organization (name, full name, description, and settings) to a destination vCD server.

**Examples**

```powershell
$refOrg = Get-Org -Name "TenantA" -Server "vcd-src.corp.local"
CopyOrg -ReferenceOrg $refOrg -DestinationCI "vcd-dst.corp.local"
```

### `CreateProviderVDC` & `PrepareCIHost`

Creates a Provider vDC backed by a vSphere Cluster/Resource Pool and optionally prepares hosts.

**Examples**

```powershell
# Create a Provider vDC with custom hardware version, host credentials, and storage policies
CreateProviderVDC `
    -DestinationCI "vcd-dst.corp.local" `
    -ResourcePoolName "Cluster01" `
    -ProviderVDCName "PvDC-Prod-01" `
    -DefaultCredential (Get-Credential -UserName "root" -Message "ESXi host credential") `
    -HighestSupportedHardwareVersion "vmx-11" `
    -StoragePolicyNames @("StoragePolicy-SAS", "StoragePolicy-SSD")
```

```powershell
# Create a Provider vDC using defaults (vmx-11 and "*" catch-all storage policy)
CreateProviderVDC `
    -DestinationCI "vcd-dst.corp.local" `
    -ResourcePoolName "Cluster02" `
    -ProviderVDCName "PvDC-Dev-01"

# Prepare a specific ESXi host inside vCD
$hostCred = Get-Credential -UserName "root" -Message "ESXi host credential"
PrepareCIHost -CIServer "vcd-dst.corp.local" -Credential $hostCred -HostName "esxi01.corp.local"
```

### `CreateOrgVDC` & `CopyOrgVDC`

Creates a new Organization vDC from scratch or copies settings from a reference Organization vDC.

**Examples**

```powershell
# Create a new AllocationVApp Org vDC with explicit resource quotas and storage policies
CreateOrgVDC `
    -Org (Get-Org -Name "TenantA" -Server "vcd-dst.corp.local") `
    -ProviderVDC (Get-ProviderVDC -Name "PvDC-Prod-01" -Server "vcd-dst.corp.local") `
    -OvDCName "TenantA-Prod" `
    -OvDCDescription "Production Org vDC" `
    -AllocationModel "AllocationVApp" `
    -OvDCStoragePolicyNames @("StoragePolicy-SAS", "StoragePolicy-SSD") `
    -OvDCStorageProfileLimit 512000 `
    -OvDCCPUAllocated 10000 `
    -OvDCMemAllocated 65536 `
    -GuaranteedCPU 0.25 `
    -GuaranteedMem 0.5 `
    -VCpuInMhz 2000 `
    -VMQuota 100 `
    -NetworkQuota 20 `
    -NicQuota 400 `
    -FastProvision $true `
    -OverCommitAllowed $true `
    -ThinProvisioned $true
```

```powershell
# Copy an existing Org vDC keeping its original name, settings, and storage profiles
CopyOrgVDC `
    -DestinationOrg (Get-Org -Name "TenantA" -Server "vcd-dst.corp.local") `
    -DestinationProviderVDC (Get-ProviderVDC -Name "PvDC-Prod-01" -Server "vcd-dst.corp.local") `
    -ReferenceOrgVDC (Get-OrgVDC -Name "TenantA-Prod" -Server "vcd-src.corp.local")
```

```powershell
# Copy an Org vDC using the "*" catch-all storage profile and overriding its name and provisioning flags
CopyOrgVDC `
    -DestinationOrg (Get-Org -Name "TenantA" -Server "vcd-dst.corp.local") `
    -DestinationProviderVDC (Get-ProviderVDC -Name "PvDC-Prod-01" -Server "vcd-dst.corp.local") `
    -ReferenceOrgVDC (Get-OrgVDC -Name "TenantA-Prod" -Server "vcd-src.corp.local") `
    -OvDCName "TenantA-Prod-New" `
    -OvDCDescription "Migrated Org vDC" `
    -CopyReferenceOrgVDCStorageProfiles $false `
    -OvDCStorageProfileLimit 1048576 `
    -FastProvision $false `
    -ThinProvisioned $true
```

### `CreateOrgVDCNetwork`, `CopyOrgVDCNetworkFromReferenceOrgVdc`, & `RemoveOrgVDCNetworks`

Manages direct-connected Org vDC networks.

**Examples**

```powershell
# Create a single direct Org vDC Network
CreateOrgVDCNetwork `
    -ExternalNetwork (Get-ExternalNetwork -Name "Ext_VLAN100" -Server "vcd-dst.corp.local") `
    -OrgVDC (Get-OrgVDC -Name "TenantA-Prod" -Server "vcd-dst.corp.local") `
    -OrgVDCNetworkName "TenantA_VLAN100" `
    -Description "Direct bridge to VLAN 100" `
    -IsShared $false
```

```powershell
# Copy all Org vDC networks from a source Org vDC to a destination Org vDC
CopyOrgVDCNetworkFromReferenceOrgVdc `
    -ReferenceOvDC (Get-OrgVDC -Name "TenantA-Prod" -Server "vcd-src.corp.local") `
    -OrgVDC (Get-OrgVDC -Name "TenantA-Prod" -Server "vcd-dst.corp.local")

# Remove all available Org vDC networks from an Org vDC
RemoveOrgVDCNetworks -OvDC (Get-OrgVDC -Name "TenantA-Test" -Server "vcd-dst.corp.local")
```

---

## vApps, VMs & Networking

### `ExportVAppToJSON`, `ImportVAppFromJSON`, & `ImportVAppFromJSONVAppExists`

Exports vApp definitions (networks, VMs, storage profiles, and NIC connections) to JSON and imports them into a destination vCD.

**Examples**

```powershell
# Export a vApp definition to an explicit JSON file path
ExportVAppToJSON `
    -vAppName "vApp-WebTier" `
    -SourceCI "vcd-src.corp.local" `
    -JSONFilePath "C:\vcd-exports\vApp-WebTier.json"
```

```powershell
# Import a vApp and its VMs from JSON, honoring VM/disk SPBM storage policies
ImportVAppFromJSON `
    -JSONFilePath "C:\vcd-exports\vApp-WebTier.json" `
    -DestinationCI "vcd-dst.corp.local" `
    -DestinationVI "vc-dst.corp.local" `
    -UseVMSpbmConfig $true
```

```powershell
# Troubleshooting: import remaining VMs into an already-created vApp (prompts per VM)
ImportVAppFromJSONVAppExists `
    -JSONFilePath "C:\vcd-exports\vApp-WebTier.json" `
    -DestinationCI "vcd-dst.corp.local" `
    -DestinationVI "vc-dst.corp.local" `
    -UseVMSpbmConfig $false
```

### `ImportVMIntoVApp`

Imports a vSphere VM into an existing or newly created vCloud vApp.

**Examples**

```powershell
# Import a VM into an existing vApp using an explicit vCD storage profile
ImportVMIntoVApp `
    -DestinationCIServer "vcd-dst.corp.local" `
    -DestinationVIServer "vc-dst.corp.local" `
    -OrgVdcName "TenantA-Prod" `
    -vAppName "vApp-WebTier" `
    -vmName "Web01" `
    -createVapp $false `
    -VdcStorageProfile "StoragePolicy-SSD" `
    -UseVMSpbmConfig $false `
    -SourceMove $true
```

```powershell
# Create a new vApp and import a VM preserving per-disk SPBM policies (cloning instead of moving)
ImportVMIntoVApp `
    -DestinationCIServer "vcd-dst.corp.local" `
    -DestinationVIServer "vc-dst.corp.local" `
    -OrgVdcName "TenantA-Prod" `
    -vAppName "vApp-DBTier" `
    -vmName "DB01" `
    -createVapp $true `
    -UseVMSpbmConfig $true `
    -SourceMove $false
```

### `CopyVAppNetworks` & `NewVAppNetworkFromOvDCNetwork`

Configures vApp network sections from either a reference vApp or an Org vDC network.

**Examples**

```powershell
# Copy all vApp network configurations from a source vApp to a destination vApp
CopyVAppNetworks `
    -DestinationvApp (Get-CIVApp -Name "vApp-WebTier" -Server "vcd-dst.corp.local") `
    -SourcevApp (Get-CIVApp -Name "vApp-WebTier" -Server "vcd-src.corp.local")
```

```powershell
# Attach a single Org vDC Network to a vApp (with explicit DestinationOvDC)
NewVAppNetworkFromOvDCNetwork `
    -vApp (Get-CIVApp -Name "vApp-WebTier" -Server "vcd-dst.corp.local") `
    -DestinationOvDC (Get-OrgVDC -Name "TenantA-Prod" -Server "vcd-dst.corp.local") `
    -OrgVDCNetworkName "TenantA_VLAN100"
```

### `SetCIVMNetworkConnection` & `CopyCIVMNetworkConnections`

Configures vCloud VM NIC connections individually or by copying from a reference VM.

**Parameters (`SetCIVMNetworkConnection`)**
* `-CIVM` *(Mandatory)* — Destination vCloud VM object.
* `-NetworkConnectionIndex` *(Mandatory, `int`)* — NIC index (e.g., `0`, `1`).
* `-NetworkToConnect` *(Mandatory, `string`)* — vApp network name.
* `-IpAddressAllocationMode` *(Mandatory, `DHCP` | `POOL` | `MANUAL`)* — IP allocation mode.
* `-IsConnected` *(Optional, `boolean`, default `$true`)* — Connection state.
* `-IPAddress` *(Optional, `ipaddress`)* — Required when `-IpAddressAllocationMode` is `MANUAL`.

**Examples**

```powershell
# Connect NIC 0 to a vApp network with a static MANUAL IP address
$ciVm = Get-CIVM -Name "Web01" -Server "vcd-dst.corp.local"
SetCIVMNetworkConnection `
    -CIVM $ciVm `
    -NetworkConnectionIndex 0 `
    -NetworkToConnect "TenantA_VLAN100" `
    -IpAddressAllocationMode "MANUAL" `
    -IPAddress "192.168.1.25" `
    -IsConnected $true
```

```powershell
# Connect NIC 1 using POOL allocation while leaving it disconnected
SetCIVMNetworkConnection `
    -CIVM $ciVm `
    -NetworkConnectionIndex 1 `
    -NetworkToConnect "TenantA_Backup" `
    -IpAddressAllocationMode "POOL" `
    -IsConnected $false
```

```powershell
# Copy all NIC network connections from a reference vCloud VM
CopyCIVMNetworkConnections `
    -DestinationCIVM (Get-CIVM -Name "Web01" -Server "vcd-dst.corp.local") `
    -ReferenceCIVM (Get-CIVM -Name "Web01" -Server "vcd-src.corp.local")
```

---

## Metadata & Troubleshooting

### `GetObjectMetadata` & `CopyObjectMetadata`

Reads and copies vCloud Director metadata across vApps, VMs, or other metadata-capable objects.

**Examples**

```powershell
# Inspect metadata on a vCloud vApp
$srcVApp = Get-CIVApp -Name "vApp-WebTier" -Server "vcd-src.corp.local"
GetObjectMetadata -Object $srcVApp

# Copy metadata from source vApp to destination vApp
$dstVApp = Get-CIVApp -Name "vApp-WebTier" -Server "vcd-dst.corp.local"
CopyObjectMetadata -SourceObject $srcVApp -DestinationObject $dstVApp
```

### `RemoveCIVMFromCIInventory`

Troubleshooting helper that unregisters a VM from vSphere (without deleting disks), removes it from vCD inventory, and re-registers it in vSphere.

**Parameters**
* `-CIVM` *(Mandatory)* — vCloud VM object to remove from vCD.
* `-VIServer` *(Mandatory, `string`)* — vCenter server where the backing VM resides.
* `-PowerOff` *(Optional, `boolean`, default `$false`)* — Automatically powers off the VM before unregistering.

**Examples**

```powershell
# Remove an already powered-off VM from vCD while preserving it in vSphere
$ciVm = Get-CIVM -Name "StuckVM01" -Server "vcd-dst.corp.local"
RemoveCIVMFromCIInventory -CIVM $ciVm -VIServer "vc-dst.corp.local"
```

```powershell
# Force power off the VM before removing from vCD and re-registering in vSphere
RemoveCIVMFromCIInventory -CIVM $ciVm -VIServer "vc-dst.corp.local" -PowerOff $true
```
