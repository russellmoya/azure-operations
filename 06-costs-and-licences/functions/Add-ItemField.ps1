function Add-ItemField {
    <#
    .SYNOPSIS
        Returns a report item with more fields. It stays a "ReportItem", so the shared functions accept it.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Item,
        [Parameter(Mandatory)] [hashtable] $Fields
    )

    $all = [ordered]@{ PSTypeName = 'ReportItem' }
    foreach ($property in $Item.PSObject.Properties) { $all[$property.Name] = $property.Value }
    foreach ($name in $Fields.Keys) { $all[$name] = $Fields[$name] }
    [pscustomobject]$all
}
