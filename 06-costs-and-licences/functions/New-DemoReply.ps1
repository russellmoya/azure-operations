function New-DemoReply {
    <#
    .SYNOPSIS
        Turns the short lines "costs" and "loads" of the sample data into full answers. Demo and tests only.
    .DESCRIPTION
        The first sample wins: an example only holds what differs from the common data.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object[]] $Samples,
        [Parameter(Mandatory)] [datetime] $Now
    )

    foreach ($sample in $Samples) { Get-Field $sample 'replies' | Where-Object { $_ } }

    $lines = [System.Collections.Generic.List[object]]::new()
    $owner = @{}
    for ($i = 0; $i -lt $Samples.Count; $i++) {
        foreach ($line in Get-Field $Samples[$i] 'costs' | Where-Object { $_ }) {
            if ($null -eq $owner[$line.id]) { $owner[$line.id] = $i }
            if ($owner[$line.id] -eq $i) { $lines.Add($line) }
        }
    }

    $today = $Now.ToUniversalTime().Date
    $thisMonth = $today.AddDays(1 - $today.Day)
    foreach ($back in 2, 1, 0) {
        $month = $thisMonth.AddMonths(-$back)
        $value = for ($day = $month; $day -lt $month.AddMonths(1) -and $day -lt $today; $day = $day.AddDays(1)) {
            $text = Format-Day $day
            foreach ($line in $lines) {
                $from = Get-Field $line 'from'
                $to = Get-Field $line 'to'
                if (($from -and $text -lt $from) -or ($to -and $text -gt $to)) { continue }
                @{
                    kind       = 'legacy'
                    tags       = Get-Field $line 'tags'
                    properties = @{
                        date = "${text}T00:00:00Z"; cost = $line.perDay; billingCurrency = (Get-Field $line 'currency') ?? 'CAD'; resourceId = $line.id
                        chargeType = (Get-Field $line 'type') ?? 'Usage'; frequency = (Get-Field $line 'frequency') ?? 'UsageBased'
                        meterDetails = @{ meterCategory = $line.service }
                    }
                }
            }
        }
        $body = ConvertTo-Json @{ value = @($value) } -Depth 6 -Compress
        [pscustomobject]@{ url = "*/usageDetails*ge%20%27$(Format-Day $month)%27*"; replies = @([pscustomobject]@{ status = 200; body = $body }) }
    }

    foreach ($load in $Samples | ForEach-Object { Get-Field $_ 'loads' } | Where-Object { $_ }) {
        $value = foreach ($name in 'cpu', 'memory') {
            $points = foreach ($hour in 1..((Get-Field $load 'hours') ?? 720)) {
                @{ timeStamp = Format-Day $today.AddHours(- $hour) 'yyyy-MM-ddTHH:mm:ssZ'; average = $load.$name * ($hour % 24 + 1) / 24; maximum = $load."${name}Minute" * ($hour % 24 + 1) / 24 }
            }
            @{ name = @{ value = @{ cpu = 'CpuPercentage'; memory = 'MemoryPercentage' }[$name] }; timeseries = @(@{ data = @($points) }) }
        }
        $body = ConvertTo-Json @{ value = @($value) } -Depth 8 -Compress
        [pscustomobject]@{ url = "*/$($load.plan)/providers/Microsoft.Insights/metrics*"; replies = @([pscustomobject]@{ status = 200; body = $body }) }
    }
}
