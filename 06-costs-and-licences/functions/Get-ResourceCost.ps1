function Get-ResourceCost {
    <#
    .SYNOPSIS
        Returns what a resource costs per day and per month (30 days), at the price of the last 7 complete days.
        If it is not known, Month is empty and Reason names the text that says why.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [string] $ResourceId
    )

    $answer = [pscustomobject]@{ Day = $null; Month = $null; Currency = ''; Reason = '' }
    # The failure itself is already a critical item of the check AzureCosts.
    try { $cost = Get-SharedData -Context $Context -Name Costs }
    catch { $answer.Reason = 'Unknown.NoCostData'; return $answer }

    $from = $cost.Period.Through.AddDays(-6)
    $rows = @($cost.ByResource[$ResourceId.ToLowerInvariant()] | Where-Object { $_ -and $_.Date -ge $from } | Sort-Object Date)
    if (-not $rows) { $answer.Reason = 'Unknown.NoCostLine'; return $answer }

    $total = 0.0
    foreach ($row in $rows) { $total += $row.Cost }
    # A resource covered by a reservation costs 0 here, but deleting it saves nothing before the end.
    if ($total -le 0) { $answer.Reason = 'Unknown.ZeroCost'; return $answer }

    $first = $rows[0].Date
    $days = ($cost.Period.Through - $first).Days + 1 - @($cost.Missing | Where-Object { $_ -ge $first }).Count
    $answer.Day = $total / $days
    $answer.Month = 30 * $answer.Day
    $answer.Currency = $cost.Currency
    $answer
}
