function Get-Text {
    <#
    .SYNOPSIS
        Returns a text in the language of the report, with its values filled in.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [string] $Key,
        [object[]] $Values = @()
    )

    if (-not $Context.Text.ContainsKey($Key)) { throw "Missing text: $Key" }
    $Context.Text[$Key] -f $Values
}
