<#
.SYNOPSIS
    3a. Azure Monitor alerts that are active now, in the whole subscription.
#>
[CmdletBinding()]
param([Parameter(Mandatory)] [object] $Context)

$check = 'AzureAlerts'
Assert-Setting -Context $Context -Name SubscriptionId

# Without timeRange, Azure returns one day only. 30 days is the longest it accepts.
$uri = "https://management.azure.com/subscriptions/$($Context.Settings.SubscriptionId)/providers/Microsoft.AlertsManagement/alerts?api-version=2019-03-01&monitorCondition=Fired&timeRange=30d&pageCount=250"

$alerts = foreach ($alert in Invoke-ReadOnlyRequest -Context $Context -Service Azure -Uri $uri -All) {
    if ((Get-Field $alert 'properties.essentials.alertState') -eq 'Closed') { continue }
    $target = [string](Get-Field $alert 'properties.essentials.targetResource')
    $rule = [string](Get-Field $alert 'properties.essentials.alertRule')
    if (-not $rule) { $rule = Get-Field $alert 'name' -Required }
    [pscustomobject]@{
        Rule       = $rule
        Target     = $target
        TargetName = (Get-Field $alert 'properties.essentials.targetResourceName') ?? $target.Split('/')[-1]
        Severity   = [int]((Get-Field $alert 'properties.essentials.severity' -Required) -replace '\D', '')
        Start      = ConvertTo-UtcDate (Get-Field $alert 'properties.essentials.startDateTime')
    }
}

# The same rule can fire many times for the same resource: one item is enough.
foreach ($group in $alerts | Group-Object { "$($_.Rule)|$($_.Target)" }) {
    $worst = @($group.Group | Sort-Object Severity)[0]
    $first = @($group.Group | Where-Object Start | Sort-Object Start | Select-Object -First 1)
    $level = if ($worst.Severity -le 1) { 'Critical' } elseif ($worst.Severity -eq 2) { 'Attention' } else { 'Information' }
    $item = @{
        Level  = $level
        Id     = "alert:$($group.Name)"
        Text   = 'Alert.Active'
        Values = $worst.Rule.Split('/')[-1], $worst.TargetName, $worst.Severity
        Since  = if ($first) { $first[0].Start }
        Link   = 'https://portal.azure.com/#view/Microsoft_Azure_Monitoring/AzureMonitoringBrowseBlade/~/alertsV2'
    }
    New-ReportItem -Context $Context -Check $check @item
}
