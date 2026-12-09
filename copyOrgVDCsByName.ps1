[CmdletBinding()]
Param(
	[Parameter(Mandatory=$true)]
	[string]$SourceCI,
	
	[Parameter(Mandatory=$true)]
	[string]$DestinationCI,
	
	[Parameter(Mandatory=$true)]
	[string[]]$OrgVDCNames,
	
	[Parameter(Mandatory=$true)]
	[string]$DestinationOrgName,
	
	[Parameter(Mandatory=$true)]
	[string]$DestinationProviderVDCName
)

Import-Module (Join-Path -Path $PSScriptRoot -ChildPath "modules\vcloudModules\vcloudFunctions.psm1")

$DestinationProviderVDC = Get-ProviderVDC -Name $DestinationProviderVDCName -Server $DestinationCI
$DestinationOrg = get-Org -Name $DestinationOrgName -Server $DestinationCI

ForEach ($OrgVDCName in $OrgVDCNames) {
	
	$RefOvDC = Get-OrgVDC -Name $OrgVDCName -Server $SourceCI
	
	CopyOrgVDC -DestinationOrg $DestinationOrg -DestinationProviderVDC $DestinationProviderVDC -ReferenceOrgVDC $RefOvDC
}