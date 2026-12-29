function Get-Field {
    <#
    .SYNOPSIS
        Reads a field such as "properties.status" from an answer. Returns nothing if it is missing.
    .PARAMETER Required
        Stops the check when the field is missing, so a changed API can never look like good news.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0)] [AllowNull()] [object] $InputObject,
        [Parameter(Mandatory, Position = 1)] [string] $Path,
        [switch] $Required
    )

    $value = $InputObject
    foreach ($name in $Path.Split('.')) {
        if ($null -eq $value) { break }
        $property = $value.PSObject.Properties[$name]
        $value = if ($property) { $property.Value } else { $null }
    }
    if ($Required -and [string]::IsNullOrEmpty([string]$value)) {
        Stop-Check -Reason UnexpectedAnswer -Detail $Path
    }
    $value
}
