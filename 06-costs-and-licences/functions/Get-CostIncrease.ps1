function Get-CostIncrease {
    <#
    .SYNOPSIS
        Finds the pairs of project and service whose cost increased in an unusual way in the last 7 days.
    .DESCRIPTION
        Sudden: more than the highest of the 5 weeks before, so a monthly charge is not a false alarm.
        Slow: a rise every week for 4 weeks. An increase stays open while the cost stays high: its usual
        level is saved for the next report. A "NoAction" decision gives the new usual level.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)] [object] $Context)

    $cost = Get-SharedData -Context $Context -Name Costs
    $limits = $Context.Settings.Limits
    $through = $cost.Period.Through
    $saved = Get-Field $Context.PreviousState 'usualLevels'

    foreach ($group in $cost.Rows | Group-Object { "$($_.Project)/$($_.Service)" }) {
        $weeks = @(0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
        $rise = @{}
        foreach ($row in $group.Group) {
            $week = [int][Math]::Floor(($through - $row.Date).Days / 7)
            if ($week -gt 5) { continue }
            $weeks[$week] += $row.Cost
            $rise[$row.Id] += if ($week -eq 0) { $row.Cost } else { - $row.Cost / 5 }
        }

        $id = Get-SafeId "cost-increase:$($group.Name)"
        $before = if ($saved) { $saved.PSObject.Properties[$id] }
        $decision = Get-Decision -Context $Context -Id $id
        if ($decision -and (Test-NoAction -Context $Context -Id $id)) { $usual = [double]$decision.Quantity }
        elseif ($before) { $usual = [double]$before.Value }
        # Without 5 weeks of history, nothing can be called unusual.
        elseif ($cost.FirstDay -gt $through.AddDays(-41)) { continue }
        else {
            $usual = @($weeks[1..5] | Sort-Object)[-1]
            $rising = $weeks[0] -gt $weeks[1] -and $weeks[1] -gt $weeks[2] -and $weeks[2] -gt $weeks[3] -and $weeks[3] -gt $weeks[4]
            if ($rising) { $usual = $weeks[4] }
        }

        $more = $weeks[0] - $usual
        if ($more -lt $limits.IncreaseAmount -or $more -lt $usual * $limits.IncreasePercent / 100) { continue }
        $main = @($rise.Keys | Sort-Object { - $rise[$_] }, { $_ })[0]
        [pscustomobject]@{
            Id       = $id
            Project  = $group.Group[0].Project
            Service  = $group.Group[0].Service
            Now      = $weeks[0]
            Usual    = $usual
            Resource = $main.Split('/')[-1]
        }
    }
}
