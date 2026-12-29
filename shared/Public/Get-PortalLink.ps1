function Get-PortalLink {
    <#
    .SYNOPSIS
        Builds the Azure portal link of a resource.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [string] $ResourceId)

    $path = ($ResourceId.Split('/') | ForEach-Object { [uri]::EscapeDataString($_) }) -join '/'
    'https://portal.azure.com/#resource' + ($path -replace '\(', '%28' -replace '\)', '%29')
}
