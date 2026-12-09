[CmdletBinding()]
Param(
	[Parameter(Mandatory=$false)]
	[string]$SourceVC = "",
	
	[Parameter(Mandatory=$false)]
	[string]$DestinationVC = "",
	
	[Parameter(Mandatory=$false)]
	[string]$ClusterName,
	
	[Parameter(Mandatory=$false)]
	[string[]]$HostNames,
	
	[Parameter(Mandatory=$false)]
	[boolean]$IgnoreLocalDisks = $true,
	
	[Parameter(Mandatory=$false)]
	[String]$FilePersistencePath = "",
	
	[Parameter(Mandatory=$true)]
	[ValidateSet("ExportToFileOnly","ImportFromFileOnly","Full","NoFileMigration")]
	[String]$ExecutionMode
)

Import-Module (Join-Path -Path $PSScriptRoot -ChildPath "modules\common\commonFunctions.psm1")
Import-Module (Join-Path -Path $PSScriptRoot -ChildPath "modules\vsphereModules\vsphereFunctions.psm1")

## Parameter setting checks
If ($ExecutionMode -eq "NoFileMigration") {
	If ($FilePersistencePath -ne "") {
		Write-Host "NoFileMigration execution mode and setting FilePersistencePath are incompatible options"
		Return -1
	}
} Else {
	If ($FilePersistencePath -eq "") {
		Write-Host "When using an execution mode different from NoFileMigration, the FilePersistencePath parameter must be set"
		Return -1
	}
}
If ($SourceVC -eq "" -and $ExecutionMode -ne "ImportFromFileOnly") {
	Write-Host "You selected the [$($ExecutionMode)] execution mode. This mode needs the SourceVC parameter to be set"
	Return -1
}
If ($DestinationVC -eq "" -and $ExecutionMode -ne "ExportToFileOnly") {
	Write-Host "You selected the [$($ExecutionMode)] execution mode. This mode needs the DestinationVC parameter to be set"
	Return -1
}
## End of parameter setting checks

If ($ClusterName) {
	$VMHCol = Get-VMHost -Location (Get-Cluster -Name $ClusterName -Server $SourceVC)
} Else {
	$VMHCol = Get-VMHost -Name $HostNames -Server $SourceVC
}
$VMCol = $VMHCol | Get-VM

## This implicates in redundancy when executing the ExportClusterStorageTagAssignments since the same code block is present
## Ideally, both functions should either take datastore collections as input parameters or cluster/vmhost collections.
$dsCol = $VMHCol | Get-Datastore
If ($IgnoreLocalDisks) { $dsCol = $dsCol | where {$_.extensiondata.summary.multiplehostaccess} } 

If ($FilePersistencePath -ne "") {
	$datastoreTagAssignmentsPath = Join-Path -Path $FilePersistencePath -ChildPath "DatastoreTagAssignments.json"
	$storagePoliciesDir = Join-Path -Path $FilePersistencePath -ChildPath "StoragePolicies"
	$vmSPSettingsDir = Join-Path -Path $FilePersistencePath -ChildPath "VMSPSettings"
}

$spExportCol = @()
$vmSPExportCol = @()

If ($ExecutionMode -ne "ImportFromFileOnly") {
	$tagAssignmentExports = ExportClusterStorageTagAssignments -Cluster $VMHCol -NoLocalDatastore $IgnoreLocalDisks
	$spCol = GetDSColAssociatedStoragePolicies -DSCol $dsCol
	If ($FilePersistencePath -ne "") {
		ConvertTo-JSON -InputObject $tagAssignmentExports -Depth 5 | Out-File -FilePath $datastoreTagAssignmentsPath
		New-Item -ItemType Directory -Path $storagePoliciesDir -Force | Out-Null
		New-Item -ItemType Directory -Path $vmSPSettingsDir -Force | Out-Null
		ForEach ($sp in $spCol) {
			$spExport = ExportSpbmStoragePolicy -SPBMStoragePolicy $sp
			ConvertTo-JSON -InputObject $spExport -Depth 3 | Out-File -FilePath (Join-Path -Path $storagePoliciesDir -ChildPath "$($sp.name).json")
			$spExportCol += $spExport
		}
		ForEach ($vm in $vmCol) {
			$vmSPExport = ExportSpbmVMConfig -VM $vm
			ConvertTo-JSON -InputObject $vmSPExport -Depth 4 | Out-File -FilePath (Join-Path -Path $vmSPSettingsDir -ChildPath "$($vm.name).json")
			$vmSPExportCol += $vmSPExport
		}
	}
}

If ($ExecutionMode -ne "ExportToFileOnly") {
	If ($ExecutionMode -eq "ImportFromFileOnly") {
		$tagAssignmentExports = ConvertFrom-JSON -InputObject (gc -raw -path $datastoreTagAssignmentsPath)
		Write-Verbose "DatastoreAssignments path: $datastoreTagAssignmentsPath"
		$spExportFiles = Get-ChildItem -Path $storagePoliciesDir
		Write-Verbose "StoragePolicies path: $storagePoliciesDir"
		$vmSPExportFiles = Get-ChildItem -Path $vmSPSettingsDir
		Write-Verbose "VMSPSettings path: $vmSPSettingsDir"
		
		ForEach ($spExportFile in $spExportFiles) {
			$spExportCol += ConvertFrom-JSON -InputObject (gc -raw -path $spExportFile.FullName)
		}
		ForEach ($vmSPExportFile in $vmSPExportFiles) {
			$vmSPExportCol += ConvertFrom-JSON -InputObject (gc -raw -path $vmSPExportFile.FullName)
		}
	}
	
	RecreateTagCategoriesFromTagAssignmentsExports -TagAssignmentExports $tagAssignmentExports -VIServer $DestinationVC
	RecreateTagsFromTagAssignmentsExports -TagAssignmentExports $tagAssignmentExports -VIServer $DestinationVC
	AssignTagsToDSFromExport -TagAssignmentExports $tagAssignmentExports -VIServer $DestinationVC
	
	RecreateSpbmStoragePolicyFromExport -StoragePolicyExports $spExportCol -VIServer $DestinationVC
	ForEach ($vmSPExport in $vmSPExportCol) {
		Write-Verbose "Iterating VM SP Config for VM: [$($vmSPExport.VMName)]"
		Write-Verbose "SP Name: [$($vmSPExport.VMSPName)]"
		SetSpbmVMConfigFromExport -ConfigExport $vmSPExport -VIServer $destinationVC -ErrorAction SilentlyContinue
	}
}