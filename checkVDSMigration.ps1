[CmdletBinding()]
Param(
	[Parameter(Mandatory=$true)]
	[string]$SourceVC,
	
	[Parameter(Mandatory=$true)]
	[string]$DestinationVC,
	
	[Parameter(Mandatory=$true)]
	[PSObject[]]$VDS,
	
	[Parameter(Mandatory=$false)]
	[string]$FindingsFilePath
)

$findings = @() 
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

Write-Verbose "Populating variables for the destination VDSs and distributed port groups"
$DestinationVDSCol = Get-VDSwitch -Server $DestinationVC -ErrorAction SilentlyContinue
$DestinationVDPGCol = Get-VDPortGroup -Server $DestinationVC -ErrorAction SilentlyContinue

Write-Host "Checking for VDSs collision on the destination"
ForEach ($VDSi in $VDSCol) {
	If ($DestinationVDSCol.Name -contains $VDSi.Name) {
		Write-Host "There seems to be a name collision for VDSs named [$($VDSi.Name)]"
		$findings += "There seems to be a name collision for VDSs named [$($VDSi.Name)]"
	}
	If ($DestinationVDSCol.Key -contains $VDSi.Key) {
		Write-Host "There seems to be a key collision for VDSs with key [$($VDSi.key)]"
		$findings += "There seems to be a key collision for VDSs with key [$($VDSi.key)]"
	}
	If ($DestinationVDSCol.ExtensionData.Uuid -contains $VDSi.ExtensionData.Uuid) {
		Write-Host "There seems to be a uuid collision for VDSs with uuid [$($VDSi.ExtensionData.Uuid)]"
		$findings += "There seems to be a uuid collision for VDSs with uuid [$($VDSi.ExtensionData.Uuid)]"
	}
}
Write-Host "Checking for VDSs collision on the destination"
ForEach ($VDPGi in $VDPGCol) {
	If ($DestinationVDPGCol.Name -contains $VDPGi.Name) {
		Write-Host "There seems to be a name collision for distributed port group named [$($VDPGi.Name)]"
		$findings += "There seems to be a name collision for distributed port group named [$($VDPGi.Name)]"
	}
	If ($DestinationVDPGCol.Key -contains $VDPGi.Key) {
		Write-Host "There seems to be a key collision for distributed port group with key [$($VDPGi.key)]"
		$findings += "There seems to be a key collision for distributed port group with key [$($VDPGi.key)]"
	}
}

if ($FindingsFilePath) {
	$findings | Out-File -FilePath $FindingsFilePath -Force
}