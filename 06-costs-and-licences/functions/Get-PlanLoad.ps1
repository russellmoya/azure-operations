function Get-PlanLoad {
    <#
    .SYNOPSIS
        Reads the load of an App Service plan during 30 days: the busiest hour and the busiest minute of one instance.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [string] $PlanId
    )

    $to = $Context.Now.Date.AddHours($Context.Now.Hour)
    $span = "$(Format-Day $to.AddDays(-30) 'yyyy-MM-ddTHH:mm:ssZ')/$(Format-Day $to 'yyyy-MM-ddTHH:mm:ssZ')"
    # An average of all instances would hide one busy instance, and an hour would hide a short peak.
    $filter = [uri]::EscapeDataString("Instance eq '*'")
    $uri = "https://management.azure.com$PlanId/providers/Microsoft.Insights/metrics?api-version=2023-10-01&metricnames=CpuPercentage,MemoryPercentage&timespan=$span&interval=PT1H&aggregation=average,maximum&`$filter=$filter&top=100"

    $load = @{ CpuPercentage = @{ Hour = 0.0; Minute = 0.0; Count = @{} }; MemoryPercentage = @{ Hour = 0.0; Minute = 0.0; Count = @{} } }
    foreach ($metric in Get-Field (Invoke-ReadOnlyRequest -Context $Context -Service Azure -Uri $uri) 'value' -Required) {
        $one = $load[(Get-Field $metric 'name.value' -Required)]
        foreach ($series in Get-Field $metric 'timeseries' | Where-Object { $_ }) {
            foreach ($point in Get-Field $series 'data' | Where-Object { $_ }) {
                $average = Get-Field $point 'average'
                $maximum = Get-Field $point 'maximum'
                if ($null -eq $average -or $null -eq $maximum) { continue }
                $one.Count[[string]$point.timeStamp] = $true
                $one.Hour = [Math]::Max($one.Hour, [double]$average)
                $one.Minute = [Math]::Max($one.Minute, [double]$maximum)
            }
        }
    }
    $cpu = $load.CpuPercentage
    $memory = $load.MemoryPercentage
    [pscustomobject]@{
        Cpu          = $cpu.Hour
        CpuMinute    = $cpu.Minute
        Memory       = $memory.Hour
        MemoryMinute = $memory.Minute
        # 28 days, with 5% of the hours allowed to be missing.
        IsMeasured   = [Math]::Min($cpu.Count.Count, $memory.Count.Count) -ge 28 * 24 * 0.95
    }
}
