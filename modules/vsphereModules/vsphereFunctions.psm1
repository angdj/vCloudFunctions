Import-Module (Join-Path -Path $PSScriptRoot -ChildPath "..\common\commonFunctions.psm1")

function ProtectedGetFolderParent {
	Param(
		[Parameter(Mandatory=$true)]
		[VMware.VimAutomation.ViCore.Impl.V1.Inventory.FolderImpl]$childFolder
	)
	
	$sourceServer = GetServerFromUid -Object $childFolder
	Get-Folder -Id $childFolder.parentId -Server $sourceServer
	
	
}
	
function ProtectedGetFullPath {
	Param (
		[Parameter(Mandatory=$true)]
		[VMware.VimAutomation.ViCore.Impl.V1.Inventory.FolderImpl]$folder,
		
		[Parameter(Mandatory=$true)]
		[boolean]$withDC=$false
	)
	
	$sourceServer = GetServerFromUid -Object $folder
	If (($folder.Parent -like "vm") -or ($folder.Parent -like "host") -or ($folder.Parent -like "network") -or ($folder.Parent -like "datastore")) {
		If (-not $withDC) {$fullPath =  $folder.Name + "\"}
		Else {$fullPath =  $folder.Parent.Parent.Name + "\" + $folder.Name + "\"}
		$fullPath
	}
	Else {
		$parent = ProtectedGetFolderParent -childFolder $folder 
		$fullPath  = (ProtectedGetFullPath -folder $parent -withDC $withDC) + $folder.Name + "\"
		$fullPath
	}
}

function GetFolderDC {
	Param (
		[Parameter(Mandatory=$true)]
		[VMware.VimAutomation.ViCore.Impl.V1.Inventory.FolderImpl]$folder
	)
	
	$sourceServer = GetServerFromUid -Object $folder
	$fullPathWithDC = ProtectedGetFullPath -folder $folder -withDC:$true
	$dcName = ($fullPathWithDC.Split('\'))[0]
	$dc = Get-Datacenter -Name $dcName -server $sourceServer
	$dc
}

function GetFolderPath {
	Param (
		[Parameter(Mandatory=$true)]
		[VMware.VimAutomation.ViCore.Impl.V1.Inventory.FolderImpl]$folder,
		
		[Parameter(Mandatory=$false)]
		[boolean]$withDC=$false
	)
	
	$sourceServer = GetServerFromUid -Object $folder
	$strPath = ProtectedGetFullPath -folder $folder -withDC $withDC
	$strPath.TrimEnd('\')
}

function SetStoragePolicyOnVM {
	Param (
		[Parameter(Mandatory=$true)]
		$VM,
		
		[Parameter(Mandatory=$true)]
		$StoragePolicy,

		[Parameter(Mandatory=$true)]
		$VIServer			
	)
	$VM = Get-VM -Name $VM -Server $VIServer
	$HDCol = Get-HardDisk -VM $VM
	
	$SPolicy = Get-SpbmStoragePolicy -Name $StoragePolicy -Server $VIServer 
	
	Set-SpbmEntityConfiguration $VM, $HDCol -StoragePolicy $SPolicy
	
}

function exportSpbmVMConfig {
	Param (
		[Parameter(Mandatory=$true)]
		$VM
	)
	
	$HDCol = $VM | Get-HardDisk
	$VMSPConfig = Get-SpbmEntityConfiguration -VM $VM
	$HDColSPConfig = Get-SpbmEntityConfiguration -HardDisk $HDCol
	
	$objProperties = @{}
	$objProperties.VMName = $VMSPConfig.Entity.Name
	$objProperties.VMSPName = $VMSPConfig.StoragePolicy.Name
	
	$objProperties.HDSPs = @()
	ForEach ($HDSPConfig in $HDColSPConfig) {
		$HDSPConfigProps = @{}
		$HDSPConfigProps.HDName = $HDSPConfig.Entity.Name
		$HDSPConfigProps.SPName = $HDSPConfig.StoragePolicy.Name
		$HDSPConfigEntry = New-Object -TypeName "PSObject" -Property $HDSPConfigProps
		$objProperties.HDSPs += $HDSPConfigEntry
	}
	
	$VMSPConfigExport = New-Object -TypeName "PSObject" -Property $objProperties
	$VMSPConfigExport
}

function setSpbmVMConfigFromExport {
	Param (
		[Parameter(Mandatory=$true)]
		$VIServer,
		
		[Parameter(Mandatory=$true)]
		$ConfigExport
	)
	
	$VM = Get-VM -Name $ConfigExport.VMName -Server $VIServer
	# $HDCol = $VM | Get-HardDisk
	$VMSPConfig = Get-SpbmEntityConfiguration -VM $VM
	# $HDColSPConfig = Get-SpbmEntityConfiguration -HardDisk $HDCol
	
	$VMSP = Get-SpbmStoragePolicy -Name $ConfigExport.VMSPName -Server $VIServer
	Set-SpbmEntityConfiguration -Configuration $VMSPConfig -StoragePolicy $VMSP
	Write-Verbose "Starting to iterate individual disks"
	ForEach ($HDSPConfig in $ConfigExport.HDSPs) {
		$hd = $VM | Get-HardDisk -Name $HDSPConfig.HDName
		Write-Verbose "Got VIM disk $($hd.name)"
		$hdInstSPConfig = Get-SpbmEntityConfiguration -HardDisk $hd
		Write-Verbose "Got SPBM config for disk $($hd.name)"
		Set-SpbmEntityConfiguration -Configuration $hdInstSPConfig -StoragePolicy $HDSPConfig.SPName
		Write-Verbose "Set SPBM config for disk $($hd.name), associated SP [$($HDSPConfig.SPName)]"
	}
}

function exportClusterStorageTagAssignments {
	Param (
		[Parameter(Mandatory=$true)]
		$Cluster,
		
		[Parameter(Mandatory=$false)]
		[boolean]$NoLocalDatastore = $false
	)
	
	$dsCol = $Cluster | Get-Datastore
	If ($NoLocalDatastore) { $dscol = $dscol | where {$_.extensiondata.summary.multiplehostaccess} }
	
	$dsColTagAssignmentDefinitions = @()
	ForEach ($ds in $dsCol) {
		$dsColTagAssignmentDefinitions += exportDSTagAssignments -Datastore $ds
	}
	
	$dsClCol = $dsCol | Get-DatastoreCluster
	ForEach ($dsCl in $dsClCol) {
		$dsColTagAssignmentDefinitions += exportDSTagAssignments -Datastore $dsCl
	}
	
	$dsColTagAssignmentDefinitions
}

function exportDSTagAssignments {
	Param (
		[Parameter(Mandatory=$true)]
		$Datastore
	)
	
	$dsTagAssignments = Get-TagAssignment -Entity $Datastore
	$objProperties = @{}
	$objProperties.DSName = $Datastore.Name
	$objProperties.DSTagAssigments = @()
	ForEach ($dsTagAssignment in $dsTagAssignments) {
		$dsTagAssignmentDefinition = @{}
		$dsTagAssignmentDefinition.TagName = $dsTagAssignment.Tag.Name
		$dsTagAssignmentDefinition.TagCategoryName = $dsTagAssignment.Tag.Category.Name
		$dsTagAssignmentDefinition.TagCategoryCardinality = $dsTagAssignment.Tag.Category.Cardinality
		$dsTagAssignmentDefinition.TagCategoryEntityTypes = $dsTagAssignment.Tag.Category.EntityType
		$dsTagAssignmentEntry = New-Object -TypeName "PSObject" -Property $dsTagAssignmentDefinition
		$objProperties.DSTagAssigments += $dsTagAssignmentEntry
	}
	$DSTagAssigmentsExport = New-Object -TypeName "PSObject" -Property $objProperties
	$DSTagAssigmentsExport
}

function recreateTagCategoriesFromTagAssignmentsExports {
	Param (
		[Parameter(Mandatory=$true)]
		$VIServer,
		
		[Parameter(Mandatory=$true)]
		$TagAssignmentExports,
		
		[Parameter(Mandatory=$false)]
		[boolean]$IgnoreEntityTypes = $true
	)
	
	$uniqueTagCats = $TagAssignmentExports.DSTagAssigments | select TagCategoryName,TagCategoryCardinality,TagCategoryEntityTypes -Unique
	If ($IgnoreEntityTypes) {
		ForEach ($tagCat in $uniqueTagCats) {
			New-TagCategory -Name $tagCat.TagCategoryName -Cardinality $tagCat.TagCategoryCardinality -Server $VIServer -Confirm:$false
		}
	} Else {
		ForEach ($tagCat in $uniqueTagCats) {
			New-TagCategory -Name $tagCat.TagCategoryName -Cardinality $tagCat.TagCategoryCardinality -EntityType $tagCat.TagCategoryEntityTypes -Server $VIServer -Confirm:$false
		}
	}
}

function recreateTagsFromTagAssignmentsExports {
	Param (
		[Parameter(Mandatory=$true)]
		$VIServer,
		
		[Parameter(Mandatory=$true)]
		$TagAssignmentExports
	)
	
	$uniqueTags = $TagAssignmentExports.DSTagAssigments | select TagCategoryName,TagName -Unique
	ForEach ($tag in $uniqueTags) {
		$tagCat = Get-TagCategory -Name $tag.TagCategoryName -Server $VIServer
		New-Tag -Name $tag.TagName -Category $tagCat -Server $VIServer -Confirm:$false
	}
}

function assignTagsToDSFromExport {
	Param (
		[Parameter(Mandatory=$true)]
		$VIServer,
		
		[Parameter(Mandatory=$true)]
		$TagAssignmentExports
	)
	
	ForEach ($tagAssignment in $TagAssignmentExports) {
		$ds = $null
		$ds = Get-Datastore -Name $tagAssignment.DSName -Server $VIServer -ErrorAction SilentlyContinue
		If ($ds.count -lt 1) {$ds = Get-DatastoreCluster -Name $tagAssignment.DSName -Server $VIServer -ErrorAction SilentlyContinue}
		ForEach ($dsTagAssignment in $tagAssignment.DSTagAssigments) {
			$tag = Get-Tag -Name $dsTagAssignment.TagName -Server $VIServer
			New-TagAssignment -tag $tag -Entity $ds -Confirm:$false
		}
	}
}

function getDSColAssociatedStoragePolicies {
	Param (
		[Parameter(Mandatory=$true)]
		$DSCol
	)
	$VIServer = getServerFromUid $DSCol[0]
	$uniqueTags = ($DSCol | Get-TagAssignment).tag | Select -unique
	If ($uniqueTags.count -lt 1) {return $null}
	
	$spbmStorPolCol = Get-SpbmStoragePolicy -Server $VIServer -ErrorAction SilentlyContinue
	$associatedSpbmStorPolCol = @()
	
	ForEach ($uniqueTag in $uniqueTags) {
		$associatedSpbmStorPolCol += $spbmStorPolCol | where {$_.AnyOfRuleSets.allofrules.anyoftags.name -contains $uniqueTag.name}
	}
	$associatedSpbmStorPolCol
}

function exportSpbmStoragePolicy {
	Param (
		[Parameter(Mandatory=$true)]
		$SPBMStoragePolicy
	)
	
	$objProperties = @{}
	$objProperties.SPName = $SPBMStoragePolicy.Name
	$objProperties.SPAnyOfTags = $SPBMStoragePolicy.AnyOfRuleSets.AllOfRules.AnyOfTags.Name
	$SimpleSPExport = New-Object -TypeName "PSObject" -Property $objProperties
	$SimpleSPExport
}

function recreateSpbmStoragePolicyFromExport {
	Param (
		[Parameter(Mandatory=$true)]
		$VIServer,
		
		[Parameter(Mandatory=$true)]
		$StoragePolicyExports
	)
	
	ForEach ($SP in $StoragePolicyExports) {
		$tags = Get-Tag -Name $SP.SPAnyOfTags -Server $VIServer
		$spbmRuleSet = New-SpbmRuleSet -AllOfRules (New-SpbmRule -AnyOfTags $tags)
		New-SpbmStoragePolicy -Name $SP.SPName -AnyOfRuleSets $spbmRuleSet -Server $VIServer
	}
}

function MigrateVMHostToAnotherVCenter {
	Param(
		[Parameter(Mandatory=$true)]
		[String[]]$VMHostNames,
		
		[Parameter(Mandatory=$true)]
		[String]$DestinationVC,
		
		[Parameter(Mandatory=$true)]
		[String]$DestinationClusterName,
		
		[Parameter(Mandatory=$true)]
		[PSCredential]$RootCredential = (Get-Credential)
	)
	
	#$sourceServer = GetvCenter -viObject $VMHost
	If ($VMHostNames.count -lt 1) {Write-Host "Parameter 'VMHostNames' does not seem to contain any names"}
	ForEach ($VMHost in $VMHostNames) {
		Add-VMHost -Name $VMHost -Location $DestinationClusterName -Credential $RootCredential -Force -Server $DestinationVC -RunAsync
	}
		
}

#UNNECESSARY - Add-VDSwitchVMHost already does exactly this
function AddVMHostsToDestinationVDS {
	Param(
		[Parameter(Mandatory=$true)]
		[PSObject[]]$VMHosts,
		
		[Parameter(Mandatory=$true)]
		[PSObject]$DestinationVDS
	)
	
	Add-VDSwitchVMHost -VDSwitch $DestinationVDS -VMHost $VMHost
}

function MigrateHostToVDS {
	Param(
		[Parameter(Mandatory=$true)]
		[PSObject[]]$VMHosts,
		
		[Parameter(Mandatory=$false)]
		[PSObject[]]$NetworkAdapters,
		
		[Parameter(Mandatory=$true)]
		[PSObject]$DestinationVDS,
		
		[Parameter(Mandatory=$true)]
		[String[]]$VmnicNames,
		
		[Parameter(Mandatory=$true)]
		[String[]]$VmkernelNames,
		
		[Parameter(Mandatory=$true)]
		[String[]]$PGNames
	)
	### It is important to make sure that PGNames and vmkernelNames are in the correct order, relative to each other
	### failure to do so might add vmknernel interfaces to incorrect port groups
	
	Add-VDSwitchVMHost -VDSwitch $DestinationVDS -VMHost $VMHosts -Confirm:$false
	
	ForEach ($VMHost in $VMHosts) {
		$pnicsOnVDS = $VMHost | Get-VMHostNetworkAdapter -Name $VmnicNames
		Write-Verbose "acting on [$($pnicsOnVDS -join '|')]"
		$VMHostFirstUplinkLeg = $pnicsOnVDS[0] 
		$VMHostRemainingLegs = $pnicsOnVDS  | where {$_ -ne $pnicsOnVDS[0]}
		
		If ($VMHostRemainingLegs.count -lt 1) {
			Write-Host "No remaining vmnics can be configured as uplinks on host $($VMHost.Name). Skipping."
			Continue
		}
		
		$vmksOnVDS = @()
		ForEach ($vmkName in $VmkernelNames) {$vmksOnVDS += $VMHost | Get-VMHostNetworkAdapter -name $vmkName}
		# $vmksOnVDS = $VMHost | Get-VMHostNetworkAdapter -name $VmkernelNames
		$pgsToMigrate = @()
		ForEach ($pgName in $PGNames) {$pgsToMigrate += $DestinationVDS | Get-VDportgroup -Name $pgName}
		# $pgsToMigrate = $DestinationVDS | Get-VDportgroup -Name $PGNames
		Add-VDSwitchPhysicalNetworkAdapter -VMHostPhysicalNic $VMHostFirstUplinkLeg -DistributedSwitch $DestinationVDS -VirtualNicPortgroup $pgsToMigrate -VMHostVirtualNic $vmksOnVDS -Confirm:$false
		
		$AdaptersToMigrate = $NetworkAdapters | where {$_.parent.vmhost.name -like $VMHost.Name}
		If ($AdaptersToMigrate.count -gt 0) {
			ForEach ($netAdapt in $AdaptersToMigrate) {	
				$netAdaptDestination = Get-NetworkAdapter -Name $netAdapt.Name -VM $netAdapt.Parent.Name -server $vcdestino
				$pgDestination = Get-VDPortgroup -Name $netAdapt.NetworkName -server $vcdestino
				Set-NetworkAdapter -NetworkAdapter $netAdaptDestination -Portgroup $pgDestination -Confirm:$false
			}
		}
		Add-VDSwitchPhysicalNetworkAdapter -VMHostPhysicalNic $VMHostRemainingLegs -DistributedSwitch $DestinationVDS -Confirm:$false
	}	
}

function IsDVPGInTrunkMode {
	Param (
		[Parameter(Mandatory=$true)]
		$DVPG
	)
	
	If ([bool]($DVPG.PSobject.Properties.name -match "VlanConfiguration")) {
		If ($DVPG.VlanConfiguration.Gettype().name -like "VlanTrunkConfigurationImpl") {
			return $true
		}
		return $false
	} Else {return $false}
}

function createPlaceholderPGForTrunk {
	Param (
		[Parameter(Mandatory=$true)]
		$SourceDVPG,
		
		[Parameter(Mandatory=$false)]
		$PlaceholderName = "",
		
		[Parameter(Mandatory=$false)]
		[int]$PlaceHolderVLId = 0
	)
	If (IsDVPGInTrunkMode -DVPG $SourceDVPG) {
		If ($PlaceholderName -eq "") {
			$PlaceHolderName = "PlaceHolder_$($SourceDVPG.Name)"
		}
		
		If ($PlaceholderVLId -eq 0) {
			$PlaceHolderVLId = $SourceDVPG.VlanConfiguration.ranges[0].StartVlanId
		}
		
		New-VDPortgroup -Name $PlaceholderName -VDSwitch $SourceDVPG.VDSwitch -VlanId $PlaceHolderVLId -Notes $SourceDVPG.VlanConfiguration.Ranges
	}
}

function convertPlaceholderPGToTrunk {
	Param (
		[Parameter(Mandatory=$true)]
		$PlaceholderDVPG
	)
	
	# $pgNames = $PlaceholderDVPG.VDSwitch.ExtensionData.Summary.PortgroupName
	# If ($pgNames -contains $NewName) {
		# Write-Host "VDSwitch [$($PlaceholderDVPG.VDSwitch.Name)] already contains a port group named [$($NewName)]"
		# return -1
	# }
	$rangesArr = $PlaceholderDVPG.Notes.Split(" ")
	Set-VDVlanConfiguration -VDPortgroup $PlaceholderDVPG -VlanTrunkRange $rangesArr -Confirm:$false
	# Set-VDPortgroup -Name $NewName -VDPortgroup $PlaceholderDVPG -Confirm:$false
 
}

function finalizePlaceholderPG {
	Param (
		[Parameter(Mandatory=$true)]
		$PlaceholderDVPG,
		
		[Parameter(Mandatory=$false)]
		$NewName = ""
	)
	
	If ($NewName -eq "") {
		$NewName = $PlaceholderDVPG.Name.Replace("PlaceHolder_","")
	}
	
	$oldDVPG = Get-VDPortgroup -Name $NewName -VDSwitch $PlaceholderDVPG.VDSwitch
	If ($oldDVPG.count -lt 2) {
		Remove-VDPortgroup -VDPortGroup $oldDVPG -Confirm:$false -ErrorAction SilentlyContinue
	}
	$pgNames = $PlaceholderDVPG.VDSwitch.ExtensionData.Summary.PortgroupName
	If ($pgNames -contains $NewName) {
		Write-Host "VDSwitch [$($PlaceholderDVPG.VDSwitch.Name)] already contains a port group named [$($NewName)]"
		return -1
	}
	# $rangesArr = $PlaceholderDVPG.Notes.Split(" ")
	# Set-VDVlanConfiguration -VDPortgroup $PlaceholderDVPG -VlanTrunkRange $rangesArr -Confirm:$false
	Set-VDPortgroup -Name $NewName -VDPortgroup $PlaceholderDVPG -Confirm:$false
}

function getVMHDKeyFromHDName {
	Param (
		[Parameter(Mandatory=$true)]
		$VM,
		
		[Parameter(Mandatory=$true)]
		[String]$HDName
	)
	
	$HDs = $VM.ExtensionData.Config.Hardware.Device | where {$_.gettype() -like "*disk*"}
	$HD = $HDs | where {$_.DeviceInfo.Label -like $HDName}
	$HD.key
}

function getVMHDIdFromDiskSpbmConfig {
	Param (
		[Parameter(Mandatory=$true)]
		$DiskSpbmConfig
	)
	
	if ($DiskSpbmConfig.Id -match '[^/]*$') { $matches[0] }
	Else { return $null }
}