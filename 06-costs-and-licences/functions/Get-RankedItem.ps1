function Get-RankedItem {
    <#
    .SYNOPSIS
        Sorts the recommendations: the saving, divided by the risk and by the effort. Then those whose
        saving is not known, with the safest and easiest first. Then those without a direct saving.
    #>
    [CmdletBinding()]
    param([object[]] $Items = @())

    $weight = @{ Low = 1; Medium = 2; High = 3 }
    $Items | Sort-Object -Property @(
        { if ($null -eq $_.Saving) { 1 } elseif ($_.Saving -eq 0) { 2 } else { 0 } }
        { - [double]$_.Saving / ($weight[$_.Risk] * $weight[$_.Effort]) }
        { $weight[$_.Risk] * $weight[$_.Effort] }
        'Id'
    )
}
