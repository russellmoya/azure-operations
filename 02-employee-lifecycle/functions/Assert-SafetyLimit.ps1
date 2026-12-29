function Assert-SafetyLimit {
    <#
    .SYNOPSIS
        Stops the run if the file removes too many people. Counts accounts that are still open:
        a departure that has started can always be finished.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)] [object] $Plan)

    $rule = Get-SafetyRule
    $leaving = @($Plan.People | Where-Object StillOpen | ForEach-Object Number)
    if ($leaving.Count -gt $rule.MaxDepartures -or $leaving.Count * 100 -gt $rule.MaxPercent * $Plan.Open) {
        Stop-Lifecycle -Reason TooManyDepartures -Detail "$($leaving.Count) / $($Plan.Open): $($leaving -join ', ')"
    }
}
