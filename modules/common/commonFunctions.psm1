function GetServerFromUid {
	Param (
		[Parameter(Mandatory=$true)]
		$Object	
	)
	If ($Object.uid -like "") {Return $null}
	[void]($Object.uid -match '@[^:]*')
	$matches[0].Trim('@')
	
<#
	.SYNOPSIS

	Gets the server name from the UID property of some PowerCLI provided object types.

	.DESCRIPTION

	Parses the UID property of a PowerCLI object, and returns the server name as string.

	.PARAMETER Object
	Specifies the object from which the server name should be retrieved.


	.OUTPUTS

	System.String. Returns a string or empty string with the server name

	.EXAMPLE

	C:\PS> GetServerFromUid -Object (Get-VM VM01)
#>
}

function GetServerFromUrl {
	Param (
		[Parameter(Mandatory=$true)]
		[string]$Url	
	)
	If ($Url -like "") {Return $null}
	[void]($Url -match '[/][^/][A-z|0-9|.]*')
	$matches[0].trim("/.")
	
<#
	.SYNOPSIS

	Gets the server name from an URL like string.

	.DESCRIPTION

	Parses a URL like string and returns the server name.

	.PARAMETER URL
	Specifies the object from which the server name should be retrieved.

	.OUTPUTS
	System.String. Returns a string or empty string with the server name

	.EXAMPLE

	C:\PS> GetServerFromUrl -URL "https://myserver.com:8080/server/app.jsp"
#>
}
