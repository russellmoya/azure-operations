function Get-EntityRoot {
    <#
    .SYNOPSIS
        Finds the strongest identifier behind another one, or returns it unchanged.
    .DESCRIPTION
        A name points to an account number only if it was seen with exactly one. If someone gives
        a device the name of another one, the name has two owners and points to nobody.
    .PARAMETER Stronger
        For each identifier, the stronger ones seen with it.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] [string] $Id,
        [Parameter(Mandatory)] [hashtable] $Stronger
    )

    if (-not $Stronger.ContainsKey($Id)) { return $Id }
    $roots = @($Stronger[$Id].Keys | ForEach-Object { Get-EntityRoot -Id $_ -Stronger $Stronger } | Sort-Object -Unique)
    if ($roots.Count -eq 1) { $roots[0] } else { $Id }
}
