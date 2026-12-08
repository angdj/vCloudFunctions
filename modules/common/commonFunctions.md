# commonFunctions.psm1 — Function Examples

Shared parsing utilities for extracting server hostnames from PowerCLI object UIDs and URL strings.

## Importing the Module

```powershell
Import-Module ".\modules\common\commonFunctions.psm1"
```

---

## `GetServerFromUid`

Parses the `Uid` property of a PowerCLI object (vSphere or vCloud) and returns the server hostname.

**Parameters**
* `-Object` *(Mandatory)* — A PowerCLI object exposing a `Uid` property.

**Examples**

```powershell
# Extract the vCenter server name from a vSphere VM object
$vm = Get-VM -Name "VM01"
GetServerFromUid -Object $vm
```

```powershell
# Extract the vCloud Director server name from an Org vDC object
$orgVdc = Get-OrgVDC -Name "OvDC01"
GetServerFromUid -Object $orgVdc
```

```powershell
# Extract the vCenter server name from a Distributed Port Group object
$pg = Get-VDPortgroup -Name "DVPG-Prod-VLAN100"
GetServerFromUid -Object $pg
```

---

## `GetServerFromUrl`

Parses a URL string and returns the server hostname/address.

**Parameters**
* `-Url` *(Mandatory, `string`)* — A URL string (for example, a vCenter or vCloud API endpoint).

**Examples**

```powershell
# Extract the server name from an HTTPS URL with a port and path
GetServerFromUrl -Url "https://vcenter01.corp.local:443/sdk"
```

```powershell
# Extract the server name from a vCloud VimServer view URL
GetServerFromUrl -Url "https://vcd-server01.corp.local/api/admin/extension/vimServer/1234"
```
