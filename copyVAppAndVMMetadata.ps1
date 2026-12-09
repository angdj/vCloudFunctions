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
	
	$srcVApp = Get-CIVApp -Name $vAppName -Server $SourceCI
	$destVApp = Get-CIVApp -Name $vAppName -Server $DestinationCI
	
	CopyObjectMetadata -SourceObject $srcVApp -DestinationObject $destVApp
	
	$CIVMCol = Get-CIVM -vApp $vApp -Server $SourceCI
	ForEach ($srcCIVM in $CIVMCol) {
		
		$destCIVM = Get-CIVM -Name $srcCIVM.Name -vApp $destVApp -Server $DestinationCI
		CopyObjectMetadata -SourceObject $srcCIVM -DestinationObject $destCIVM	
	}
}