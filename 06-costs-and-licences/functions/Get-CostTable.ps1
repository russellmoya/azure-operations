function Get-CostTable {
    <#
    .SYNOPSIS
        Adds up the costs by project, by service or in total, with a forecast for the month.
    .DESCRIPTION
        Forecast = cost so far, plus the average usage of the last 7 days for each day left, plus the
        monthly charges of last month that have not come yet. A purchase is not part of the average.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [ValidateSet('All', 'Project', 'Service')] [string] $By
    )

    $cost = Get-SharedData -Context $Context -Name Costs
    $period = $cost.Period
    $weekStart = $period.Through.AddDays(-6)
    $weekDays = 7 - @($cost.Missing | Where-Object { $_ -ge $weekStart }).Count
    $budgets = @{}
    if ($By -eq 'All') { $budgets[''] = $Context.Settings.Azure.Budget }
    if ($By -eq 'Project') { $budgets = $Context.Settings.Azure.ProjectBudgets }

    # Days that still have to be estimated: those to come, and those without data.
    $monthEnd = $period.Month.AddMonths(1).AddDays(-1)
    $gaps = @($cost.Missing | Where-Object { $_ -ge $period.Month }).Count
    $left = ($monthEnd - $period.Month).Days + 1 - $period.Days + $gaps
    $lastGaps = @($cost.Missing | Where-Object { $_ -ge $period.LastMonth -and $_ -lt $period.Month }).Count
    $lastLeft = [Math]::Max(0, ($period.Month.AddDays(-1) - $period.Through).Days) + $lastGaps

    $names = @($cost.Rows | Group-Object { if ($By -eq 'All') { '' } else { $_.$By } })
    $found = foreach ($group in $names) {
        $sum = @{ Month = 0.0; Last = 0.0; Week = 0.0; Now = 0.0; Before = 0.0 }
        $charges = @{}
        $come = @{}
        foreach ($row in $group.Group) {
            if ($row.Date -ge $period.Month) { $sum.Month += $row.Cost }
            elseif ($row.Date -ge $period.LastMonth) { $sum.Last += $row.Cost }
            if ($row.IsUsage -and $row.Date -ge $weekStart) { $sum.Week += $row.Cost }
            if ($row.Date -ge $period.Start -and $row.Date -le $period.End) { $sum.Now += $row.Cost }
            if ($row.Date -ge $period.EarlierStart -and $row.Date -le $period.EarlierEnd) { $sum.Before += $row.Cost }
            if ($row.IsMonthly) {
                $key = "$($row.Id)|$($row.Service)"
                if ($row.Date -ge $period.Month) { $come[$key] = $true }
                elseif ($row.Date -ge $period.LastMonth) { $charges[$key] += $row.Cost }
            }
        }
        $expected = 0.0
        foreach ($key in $charges.Keys) { if (-not $come[$key]) { $expected += $charges[$key] } }
        $average = if ($weekDays) { $sum.Week / $weekDays } else { 0.0 }

        [pscustomobject]@{
            Name         = $group.Name
            Month        = $sum.Month
            Forecast     = $sum.Month + $average * $left + $expected
            LastMonth    = $sum.Last
            LastForecast = $sum.Last + $average * $lastLeft
            Now          = $sum.Now / (($period.End - $period.Start).Days + 1)
            Before       = $sum.Before / (($period.EarlierEnd - $period.EarlierStart).Days + 1)
            Budget       = [double]$budgets[$group.Name]
        }
    }
    $found | Sort-Object -Property @{ Expression = 'Forecast'; Descending = $true }, Name

    # A budget without any cost is shown too: its project may be misspelled.
    foreach ($name in $budgets.Keys | Where-Object { $_ -and $_ -notin $names.Name } | Sort-Object) {
        [pscustomobject]@{ Name = $name; Month = 0.0; Forecast = 0.0; LastMonth = 0.0; LastForecast = 0.0; Now = 0.0; Before = 0.0; Budget = [double]$budgets[$name] }
    }
}
