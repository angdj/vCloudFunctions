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
$DestinationOrg = get-Org -Name $DestinationOrgName -Server $DestinationCI -ErrorAction SilentlyContinue
If (@($DestinationProviderVDC).Count -ne 1) {
	Write-Host "None or more than one (1) Provider vDC named [$($DestinationProviderVDCName)] was found on destination [$($DestinationCI)]"
	Return -1
}
If (@($DestinationOrg).Count -ne 1) {
	Write-Host "None or more than one (1) Organization named [$($DestinationOrgName)] was found on destination [$($DestinationCI)]"
	Return -1
}

ForEach ($OrgVDCName in $OrgVDCNames) {
	
	$RefOvDC = Get-OrgVDC -Name $OrgVDCName -Server $SourceCI -ErrorAction SilentlyContinue
	If (@($RefOvDC).Count -ne 1) {
		Write-Host "Skipping Org vDC [$($OrgVDCName)]: none or more than one (1) found on source [$($SourceCI)]"
		Continue
	}

	If (Get-OrgVDC -Name $OrgVDCName -Org $DestinationOrg -Server $DestinationCI -ErrorAction SilentlyContinue) {
		Write-Host "Org vDC [$($OrgVDCName)] already exists in Organization [$($DestinationOrg.Name)] on destination [$($DestinationCI)]. Skipping."
		Continue
	}

	CopyOrgVDC -DestinationOrg $DestinationOrg -DestinationProviderVDC $DestinationProviderVDC -ReferenceOrgVDC $RefOvDC
}