function Get-SavingTotal {
    <#
    .SYNOPSIS
        Adds up the savings as a text. Each target counts once, with its highest saving. Two currencies are
        never added. If one saving is not known, the total says "at least". Returns nothing without any amount.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [object[]] $Items = @()
    )

    $best = @{}
    $isComplete = $true
    foreach ($item in $Items) {
        if ($null -eq $item.Saving) { $isComplete = $false; continue }
        if ($item.Saving -gt 0 -and (-not $best[$item.Target] -or $item.Saving -gt $best[$item.Target].Saving)) { $best[$item.Target] = $item }
    }
    if (-not $best.Count) { return }

    $sums = @{}
    foreach ($item in $best.Values) { $sums[$item.Currency] += $item.Saving }
    $total = ($sums.Keys | Sort-Object | ForEach-Object { Format-Money -Context $Context -Amount $sums[$_] -Currency $_ }) -join ' + '
    if ($isComplete) { $total } else { Get-Text -Context $Context -Key 'Total.AtLeast' -Values $total }
}
