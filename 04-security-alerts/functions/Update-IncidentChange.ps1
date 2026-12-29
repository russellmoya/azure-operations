function Update-IncidentChange {
    <#
    .SYNOPSIS
        Says if each incident is new, has more alerts, or is still open. Returns the state for the next report.
    .DESCRIPTION
        The state holds only fingerprints of alert numbers. If a source failed, its earlier
        fingerprints are kept: its alerts must not look new next time.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [object[]] $Incidents,
        [bool] $KeepPrevious
    )

    $before = @{}
    if ($Context.PreviousState) { foreach ($item in $Context.PreviousState.items) { $before[[string]$item] = $true } }

    $now = foreach ($incident in $Incidents) {
        $marks = @($incident.Alerts | ForEach-Object { Get-ShortHash "$($_.Source)|$($_.Id)" })
        $known = @($marks | Where-Object { $before.ContainsKey($_) }).Count
        if ($Context.PreviousState) { $incident.Change = if ($known -eq 0) { 'New' } elseif ($known -lt $marks.Count) { 'More' } else { 'Open' } }
        $marks
    }
    $items = @($now) + @(if ($KeepPrevious) { $before.Keys })
    [ordered]@{ version = 1; date = $Context.Now; items = @($items | Where-Object { $_ } | Sort-Object -Unique) }
}
