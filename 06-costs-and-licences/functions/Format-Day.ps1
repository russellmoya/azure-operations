function Format-Day {
    <#
    .SYNOPSIS
        Shows a day of the Azure costs. These are UTC days: they are never moved to another time zone.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] [datetime] $Date,
        [string] $Format = 'yyyy-MM-dd'
    )

    $Date.ToString($Format, [cultureinfo]::InvariantCulture)
}
