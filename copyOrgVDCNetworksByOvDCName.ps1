[CmdletBinding()]
Param(
	[Parameter(Mandatory=$true)]
	[string]$SourceCI,
	
	[Parameter(Mandatory=$true)]
	[string]$DestinationCI,
	
	[Parameter(Mandatory=$true)]
	[string]$OrgVDCName
)

Import-Module (Join-Path -Path $PSScriptRoot -ChildPath "modules\vcloudModules\vcloudFunctions.psm1")

$refOrgVDC = Get-OrgVDC -Name $OrgVDCName -Server $SourceCI
$destinationOrgVDC = Get-OrgVDC -Name $OrgVDCName -Server $DestinationCI

copyOrgVDCNetworkFromReferenceOrgVdc -ReferenceOvDC $refOrgVDC -OrgVDC $destinationOrgVDC