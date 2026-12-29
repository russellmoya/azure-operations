<#
.SYNOPSIS
    2. Opens each app address and measures the time. A second try comes before any bad news.
#>
[CmdletBinding()]
param([Parameter(Mandatory)] [object] $Context)

$check = 'AppAddresses'
if (-not $Context.Settings.Apps) { Stop-Check -Reason NothingConfigured }

foreach ($app in $Context.Settings.Apps) {
    try {
        $expected = $app['ExpectedStatus'] ?? 200
        $limit = $app['MaxSeconds'] ?? $Context.Settings.Limits.AppMaxSeconds
        $result = Test-AppAddress -Context $Context -Address $app.Address -ExpectedStatus $expected -MaxSeconds $limit

        $item = @{ Id = "app:$($app.Name)"; Link = $app.Address }
        switch ($result.State) {
            'NoAnswer' { $item += @{ Level = 'Critical'; Text = 'App.Down'; Values = $app.Name } }
            'ServerError' { $item += @{ Level = 'Critical'; Text = 'App.Error'; Values = $app.Name, $result.Status } }
            'Unexpected' { $item += @{ Level = 'Attention'; Text = 'App.Unexpected'; Values = $app.Name, $result.Status, $expected } }
            'Slow' { $item += @{ Level = 'Attention'; Text = 'App.Slow'; Values = $app.Name, $result.Seconds, $limit } }
            'Good' {
                if ($result.Tries -eq 1) { $item = $null }
                else { $item += @{ Level = 'Information'; Text = 'App.Slept'; Values = $app.Name, $result.Seconds } }
            }
        }
        if ($item) { New-ReportItem -Context $Context -Check $check @item }
    }
    catch {
        New-FailedCheckItem -Context $Context -Check $check -ErrorRecord $_ -Target $app.Name -Link $app.Address
    }
}
