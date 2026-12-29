function Test-AppAddress {
    <#
    .SYNOPSIS
        Opens an app address. If the result is not good, waits and tries once more, because the app may have been asleep.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [uri] $Address,
        [int] $ExpectedStatus = 200,
        [Parameter(Mandatory)] [double] $MaxSeconds
    )

    foreach ($try in 1, 2) {
        # The second try gets more time: starting a sleeping app is slow.
        $reply = Invoke-HttpGet -Context $Context -Uri $Address -TimeoutSec (30 * $try) -MaximumRedirection 5
        $seconds = [Math]::Round($reply.DurationMs / 1000, 1)
        $state = if ($reply.Problem) { 'NoAnswer' }
        elseif ($reply.Status -eq $ExpectedStatus) { if ($seconds -gt $MaxSeconds) { 'Slow' } else { 'Good' } }
        elseif ($reply.Status -ge 500) { 'ServerError' }
        else { 'Unexpected' }

        if ($state -eq 'Good') { break }
        if ($try -eq 1 -and -not $Context.IsDemo) {
            Start-Sleep -Seconds $Context.Settings.Limits.SecondTryWaitSeconds
        }
    }

    [pscustomobject]@{
        State   = $state
        Status  = $reply.Status
        Seconds = $seconds
        Tries   = $try
    }
}
