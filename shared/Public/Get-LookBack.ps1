function Get-LookBack {
    <#
    .SYNOPSIS
        Returns the date from which a check looks for failures.
    .DESCRIPTION
        24 hours, or since this check last ran completely, if that is older: the weekend on
        Monday, or the days when the check could not run.
        If this check still had an open item, look back to its start: a failure is solved
        when something succeeds later, not when time passes. Never more than 30 days.
    #>
    [CmdletBinding()]
    [OutputType([datetime])]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [string] $Check
    )

    $since = $Context.Now.AddHours(-24)
    $state = $Context.PreviousState
    if ($state) {
        $dates = @(Get-Field $state "checks.$Check")
        $dates += $state.items | Where-Object { $_.check -eq $Check -and $_.level -ne 'Information' -and -not $_.cannotRun } | ForEach-Object { $_.since; $_.firstSeen }
        foreach ($date in $dates) {
            $utc = ConvertTo-UtcDate $date
            if ($utc -and $utc -lt $since) { $since = $utc }
        }
    }
    $limit = $Context.Now.AddDays(-30)
    if ($since -lt $limit) { $limit } else { $since }
}
