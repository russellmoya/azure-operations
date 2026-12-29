<#
.SYNOPSIS
    3b. Problems, advice and maintenance announced by Azure for the chosen regions.
#>
[CmdletBinding()]
param([Parameter(Mandatory)] [object] $Context)

$check = 'AzureServiceHealth'
Assert-Setting -Context $Context -Name SubscriptionId

# Without queryStartTime, Azure returns three days only and hides older problems that are still open.
$from = [uri]::EscapeDataString($Context.Now.AddDays(-90).ToString('M/d/yyyy', [cultureinfo]::InvariantCulture))
$uri = "https://management.azure.com/subscriptions/$($Context.Settings.SubscriptionId)/providers/Microsoft.ResourceHealth/events?api-version=2025-05-01&queryStartTime=$from"
$wanted = @($Context.Settings.Regions | ForEach-Object { $_ -replace '\s', '' })

foreach ($notice in Invoke-ReadOnlyRequest -Context $Context -Service Azure -Uri $uri -All) {
    if ((Get-Field $notice 'properties.status' -Required) -ne 'Active') { continue }

    $regions = @(
        foreach ($impact in Get-Field $notice 'properties.impact') {
            foreach ($region in Get-Field $impact 'impactedRegions') { (Get-Field $region 'impactedRegion') -replace '\s', '' }
        }
    )
    # A notice without a region is kept: better one item too many than a hidden problem.
    $near = -not $wanted -or -not $regions -or 'Global' -in $regions -or @($regions | Where-Object { $_ -in $wanted })
    if (-not $near) { continue }

    $level, $text = switch (Get-Field $notice 'properties.eventType' -Required) {
        { $_ -in 'ServiceIssue', 'EmergingIssues' } { 'Critical', 'Service.Issue'; break }
        'PlannedMaintenance' { 'Information', 'Service.Planned'; break }
        { $_ -in 'RCA', 'Billing' } { 'Information', 'Service.Advisory'; break }
        default { 'Attention', 'Service.Advisory' }
    }
    $number = Get-Field $notice 'name' -Required
    $item = @{
        Level  = $level
        Id     = "service:$number"
        Text   = $text
        # Azure hides the title of some security notices.
        Values = (Get-Field $notice 'properties.title') ?? $number
        Since  = Get-Field $notice 'properties.impactStartTime'
        Link   = 'https://portal.azure.com/#view/Microsoft_Azure_Health/AzureHealthBrowseBlade/~/serviceIssues'
    }
    New-ReportItem -Context $Context -Check $check @item
}
