function Get-CostPeriod {
    <#
    .SYNOPSIS
        Chooses the days to show and to compare. All dates are UTC days, as in the Azure costs.
    .DESCRIPTION
        Compares this month, up to the last complete day, with the same days of the month before.
        With fewer than 7 complete days, the month that just ended is compared instead.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [datetime] $Now,
        [Parameter(Mandatory)] [int] $DelayDays
    )

    $today = $Now.ToUniversalTime().Date
    $through = $today.AddDays(-$DelayDays)
    $month = $today.AddDays(1 - $today.Day)
    $days = [Math]::Max(0, ($through - $month).Days + 1)

    $start = if ($days -ge 7) { $month } else { $month.AddMonths(-1) }
    $end = if ($days -ge 7 -or $through -lt $month) { $through } else { $month.AddDays(-1) }
    $earlierStart = $start.AddMonths(-1)
    $earlierEnd = $earlierStart.AddDays(($end - $start).Days)
    if ($earlierEnd -ge $start) { $earlierEnd = $start.AddDays(-1) }

    [pscustomobject]@{
        Through      = $through
        Month        = $month
        LastMonth    = $month.AddMonths(-1)
        First        = $month.AddMonths(-2)
        Days         = $days
        Start        = $start
        End          = $end
        EarlierStart = $earlierStart
        EarlierEnd   = $earlierEnd
        # Azure can change a month until the 5th day of the next one, and shows it some days later.
        LastIsFinal  = $today -ge $month.AddDays(4 + $DelayDays)
    }
}
