[CmdletBinding()]
Param(
	[Parameter(Mandatory=$true)]
	[string]$SourceVC,
	
	[Parameter(Mandatory=$true)]
	[string]$DestinationVC,
	
	[Parameter(Mandatory=$true)]
	[string]$SourceCI,
	
	[Parameter(Mandatory=$true)]
	[string]$DestinationCI,
	
	[Parameter(Mandatory=$true)]
	[string[]]$ExternalNetworkNames,
	
	[Parameter(Mandatory=$false)]
	[boolean]$MigrateTrunkVLANs = $true
)

Import-Module (Join-Path -Path $PSScriptRoot -ChildPath "modules\common\commonFunctions.psm1")
Import-Module (Join-Path -Path $PSScriptRoot -ChildPath "modules\vsphereModules\vsphereFunctions.psm1")
Import-Module (Join-Path -Path $PSScriptRoot -ChildPath "modules\vcloudModules\vcloudFunctions.psm1")

$extNetsWithTrunkVLANBacking = @()
ForEach ($ExternalNetworkName in $ExternalNetworkNames) {
	$refExternalNetwork = Get-ExternalNetwork -Name $ExternalNetworkName -Server $SourceCI -ErrorAction SilentlyContinue
	If (@($refExternalNetwork).Count -ne 1) {
		Write-Host "Skipping External Network [$($ExternalNetworkName)]: none or more than one (1) found on source [$($SourceCI)]"
		Continue
	}
	## Checked before the trunk/non-trunk split so that both creation paths are covered
	If (Get-ExternalNetwork -Name $ExternalNetworkName -Server $DestinationCI -ErrorAction SilentlyContinue) {
		Write-Host "External Network [$($ExternalNetworkName)] already exists on destination [$($DestinationCI)]. Skipping."
		Continue
	}
	Write-Verbose "Iterating External Network [$($refExternalNetwork.Name)] with VLANID $($refExternalNetwork.VLANID)"
	If ($refExternalNetwork.VlanId -eq 4095) {$extNetsWithTrunkVLANBacking += $refExternalNetwork}
	Else {
		CopyVCloudExternalNetwork -ReferenceExternalNetwork $refExternalNetwork -DestinationCI $DestinationCI -SourceVI $SourceVC `
		 -DestinationVI $DestinationVC
	}
}

If (-not $MigrateTrunkVLANs) {return}

ForEach ($trunkExtNet in $extNetsWithTrunkVLANBacking) {
	
	$srcdvpg = GetDVPGFromExternalNetwork -ExternalNetwork $trunkExtNet -VIServer $SourceVC
	$dvpg = Get-VDPortgroup -Name $srcdvpg.name -Server $DestinationVC
	Write-Verbose "Found Port group [$($dvpg.name)]"
	If (IsDVPGInTrunkMode -DVPG $dvpg) {
		$ExternalNetworkIPScopeGW = $trunkExtNet.ExtensionData.Configuration.IpScopes.ipscope[0].Gateway
		$ExternalNetworkIPScopeMask = $trunkExtNet.ExtensionData.Configuration.IpScopes.ipscope[0].Netmask
		$ExternalNetworkIPScopeStartAddress = $trunkExtNet.ExtensionData.Configuration.IpScopes.ipscope[0].IpRanges.IpRange[0].startaddress
		$ExternalNetworkIPScopeEndAddress = $trunkExtNet.ExtensionData.Configuration.IpScopes.ipscope[0].IpRanges.IpRange[0].endaddress
		$ExternalNetworkIPScopeDNS1 = $trunkExtNet.ExtensionData.Configuration.IpScopes.ipscope[0].Dns1
		$ExternalNetworkIPScopeDNS2 = $trunkExtNet.ExtensionData.Configuration.IpScopes.ipscope[0].Dns2
		$ExternalNetworkIPScopeDNSSuffix = $trunkExtNet.ExtensionData.Configuration.IpScopes.ipscope[0].DnsSuffix
		$placeholderDVPG = CreatePlaceholderPGForTrunk -SourceDVPG $dvpg
		Sleep 20
		$newExtNet = CreateVCloudExternalNetwork -DestinationCI $DestinationCI -DestinationVI $DestinationVC -PortGroupName $placeholderDVPG.Name `
		 -ExternalNetworkName $trunkExtNet.Name -ExternalNetworkDescription $trunkExtNet.Description -ExternalNetworkIPScopeDNS1 $ExternalNetworkIPScopeDNS1 `
		 -ExternalNetworkIPScopeDNS2 $ExternalNetworkIPScopeDNS2 -ExternalNetworkIPScopeDNSSuffix $ExternalNetworkIPScopeDNSSuffix `
		 -ExternalNetworkIPScopeGW $ExternalNetworkIPScopeGW -ExternalNetworkIPScopeMask $ExternalNetworkIPScopeMask `
		 -ExternalNetworkIPScopeStartAddress $ExternalNetworkIPScopeStartAddress -ExternalNetworkIPScopeEndAddress $ExternalNetworkIPScopeEndAddress
		$placeholderDVPG = ConvertPlaceholderPGToTrunk -PlaceholderDVPG $placeholderDVPG
		
		$netAdaptersOnDVPG = Get-NetworkAdapter -RelatedObject $dvpg
		Write-Verbose "$($netAdaptersOnDVPG.Count) network adapter(s) were found on port group [$($dvpg.name)]"
		ForEach ($netAdapt in $netAdaptersOnDVPG) {
			Set-NetworkAdapter -NetworkAdapter $netAdapt -Portgroup $placeholderDVPG -Confirm:$false
			#Might be better to use Set-NetworkAdapter with all adapters. i.e. $netAdaptersOnDVPG
		}
		$netAdaptersOnNewPG = Get-NetworkAdapter -RelatedObject $placeholderDVPG
		$netAdaptersOnDVPG = Get-NetworkAdapter -RelatedObject $dvpg
		Write-Verbose "$($netAdaptersOnNewPG.Count) network adapter(s) were found on port group [$($placeholderDVPG.name)]"
		Write-Verbose "$($netAdaptersOnDVPG.Count) network adapter(s) remain on port group [$($dvpg.name)]"
		
		If ($netAdaptersOnDVPG.Count -eq 0) {
			FinalizePlaceholderPG -PlaceholderDVPG $placeholderDVPG -NewName $dvpg.name
		}
		
		
	} Else {
		Write-Host "Port group [$($dvpg.name)] does not seem to be configured to use vlan trunk ranges"
	}
}