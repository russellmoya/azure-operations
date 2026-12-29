function Get-ODataType {
    <#
    .SYNOPSIS
        Returns the short type of an object from Graph, such as "deviceEvidence" or "group".
    .DESCRIPTION
        Get-Field cannot read "@odata.type": it takes the point for a path. Without a type we would
        miss a device or a group in silence, so a missing type stops the source.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory, Position = 0)] [AllowNull()] [object] $InputObject)

    $property = if ($null -ne $InputObject) { $InputObject.PSObject.Properties['@odata.type'] }
    if (-not $property -or -not $property.Value) { Stop-Check -Reason UnexpectedAnswer -Detail '@odata.type' }
    ([string]$property.Value).Split('.')[-1]
}
