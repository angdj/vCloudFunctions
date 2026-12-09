[CmdletBinding()]
Param(
	[Parameter(Mandatory=$true)]
	[string]$SourceCI,
	
	[Parameter(Mandatory=$true)]
	[string]$DestinationCI,
	
	[Parameter(Mandatory=$true)]
	[string[]]$vAppNames
)

Import-Module (Join-Path -Path $PSScriptRoot -ChildPath "modules\vcloudModules\vcloudFunctions.psm1")

ForEach ($vAppName in $vAppNames) {
	
	$srcVApp = Get-CIVApp -Name $vAppName -Server $SourceCI -ErrorAction SilentlyContinue
	$destVApp = Get-CIVApp -Name $vAppName -Server $DestinationCI -ErrorAction SilentlyContinue

	## Metadata is copied onto existing objects, so both sides must resolve to exactly one vApp
	If (@($srcVApp).Count -ne 1) {
		Write-Host "Skipping vApp [$($vAppName)]: none or more than one (1) found on source [$($SourceCI)]"
		Continue
	}
	If (@($destVApp).Count -ne 1) {
		Write-Host "Skipping vApp [$($vAppName)]: none or more than one (1) found on destination [$($DestinationCI)]"
		Continue
	}

	CopyObjectMetadata -SourceObject $srcVApp -DestinationObject $destVApp

	$CIVMCol = Get-CIVM -vApp $srcVApp -Server $SourceCI
	ForEach ($srcCIVM in $CIVMCol) {

		$destCIVM = Get-CIVM -Name $srcCIVM.Name -vApp $destVApp -Server $DestinationCI -ErrorAction SilentlyContinue
		If (@($destCIVM).Count -ne 1) {
			Write-Host "Skipping VM [$($srcCIVM.Name)] in vApp [$($vAppName)]: none or more than one (1) found on destination [$($DestinationCI)]"
			Continue
		}
		CopyObjectMetadata -SourceObject $srcCIVM -DestinationObject $destCIVM
	}
}