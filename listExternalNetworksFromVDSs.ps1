[CmdletBinding()]
Param(	
	[Parameter(Mandatory=$true)]
	[string]$SourceCI,
	
	[Parameter(Mandatory=$true)]
	[PSObject[]]$VDS,
	
	[Parameter(Mandatory=$false)]
	[string]$SourceVC
)

Import-Module (Join-Path -Path $PSScriptRoot -ChildPath "modules\vcloudModules\vcloudFunctions.psm1")

If ($VDS.Count -lt 1) {
	Write-Host "No VDS was specified or found"
	Return -1
}
If ($VDS[0].GetType().Name -like "*string*") {
	Write-Verbose "VDS parameter was populated with string from analysing its first index"
	Write-Verbose "Searching source vCenter [$($SourceVC)] for VDSs with names from the list provided by the VDS parameter"
	$VDSCol = Get-VDSwitch -Name $VDS -Server $SourceVC -ErrorAction SilentlyContinue
	If ($VDSCol.Count -lt 1) {
		Write-Host "No VDS was specified or found"
		Return -1
	}
} Else { $VDSCol = $VDS }

$VDPGCol = $VDSCol | Get-VDPortGroup

ListExternalNetworksFromPGCollection -PGCollection $VDPGCol -CIServer $SourceCI