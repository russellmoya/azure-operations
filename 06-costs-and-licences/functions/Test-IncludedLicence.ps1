function Test-IncludedLicence {
    <#
    .SYNOPSIS
        Says whether one product includes another, directly or through a third one.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)] [hashtable] $Pairs,
        [Parameter(Mandatory)] [string] $Small,
        [Parameter(Mandatory)] [string] $Large
    )

    foreach ($next in $Pairs.ContainsKey($Small) ? $Pairs[$Small] : @()) {
        if ($next -eq $Large -or (Test-IncludedLicence -Pairs $Pairs -Small $next -Large $Large)) { return $true }
    }
    $false
}
