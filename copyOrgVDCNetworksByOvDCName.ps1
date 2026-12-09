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

$refOrgVDC = Get-OrgVDC -Name $OrgVDCName -Server $SourceCI -ErrorAction SilentlyContinue
$destinationOrgVDC = Get-OrgVDC -Name $OrgVDCName -Server $DestinationCI -ErrorAction SilentlyContinue
If (@($refOrgVDC).Count -ne 1) {
	Write-Host "None or more than one (1) Org vDC named [$($OrgVDCName)] was found on source [$($SourceCI)]"
	Return -1
}
If (@($destinationOrgVDC).Count -ne 1) {
	Write-Host "None or more than one (1) Org vDC named [$($OrgVDCName)] was found on destination [$($DestinationCI)]"
	Return -1
}

## CopyOrgVDCNetworkFromReferenceOrgVdc skips any network that already exists in the destination Org vDC

CopyOrgVDCNetworkFromReferenceOrgVdc -ReferenceOvDC $refOrgVDC -OrgVDC $destinationOrgVDC