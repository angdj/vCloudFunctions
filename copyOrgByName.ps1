[CmdletBinding()]
Param(
	[Parameter(Mandatory=$true)]
	[string]$SourceCI,
	
	[Parameter(Mandatory=$true)]
	[string]$DestinationCI,
	
	[Parameter(Mandatory=$true)]
	[string]$OrgName
)

Import-Module (Join-Path -Path $PSScriptRoot -ChildPath "modules\vcloudModules\vcloudFunctions.psm1")

$refOrg = Get-Org -Name $OrgName -Server $SourceCI -ErrorAction SilentlyContinue
If (@($refOrg).Count -ne 1) {
	Write-Host "None or more than one (1) Organization named [$($OrgName)] was found on source [$($SourceCI)]"
	Return -1
}

If (Get-Org -Name $OrgName -Server $DestinationCI -ErrorAction SilentlyContinue) {
	Write-Host "Organization [$($OrgName)] already exists on destination [$($DestinationCI)]. Skipping."
	Return
}

CopyOrg -ReferenceOrg $refOrg -DestinationCI $DestinationCI