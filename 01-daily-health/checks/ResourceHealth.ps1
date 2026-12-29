<#
.SYNOPSIS
    1. Health that Azure reports for the resources of the chosen groups.
#>
[CmdletBinding()]
param([Parameter(Mandatory)] [object] $Context)

$check = 'ResourceHealth'
if (-not $Context.Settings.ResourceGroups) { Stop-Check -Reason NothingConfigured }

$levels = @{ Down = 'Critical'; Stopped = 'Attention'; Degraded = 'Attention'; Unknown = 'Information' }
$total = 0
$silent = 0

foreach ($group in $Context.Settings.ResourceGroups) {
    try {
        $resources = @(Get-GroupResource -Context $Context -Group $group)
        $uri = "https://management.azure.com/subscriptions/$($Context.Settings.SubscriptionId)/resourceGroups/$([uri]::EscapeDataString($group))/providers/Microsoft.ResourceHealth/availabilityStatuses?api-version=2025-05-01"
        $statuses = @(Invoke-ReadOnlyRequest -Context $Context -Service Azure -Uri $uri -All)

        $seen = @(
            foreach ($status in $statuses) {
                (Get-Field $status 'id' -Required) -replace '(?i)/providers/Microsoft\.ResourceHealth/.*$', ''
            }
        )
        $total += $resources.Count
        $silent += @($resources | Where-Object { $_.id -notin $seen }).Count

        for ($i = 0; $i -lt $statuses.Count; $i++) {
            $state = Get-Field $statuses[$i] 'properties.availabilityState' -Required
            if ($state -eq 'Available') { continue }

            # A machine that somebody stopped is not a failure, but may be a mistake.
            $origin = "$(Get-Field $statuses[$i] 'properties.reasonType') $(Get-Field $statuses[$i] 'properties.context')"
            $kind = if ($state -eq 'Unavailable') {
                if ($origin -match '(user|customer)[ -]?initiated') { 'Stopped' } else { 'Down' }
            }
            elseif ($state -eq 'Degraded') { 'Degraded' }
            else { 'Unknown' }

            $item = @{
                Level  = $levels[$kind]
                Id     = "resource:$($seen[$i])"
                Text   = "Resource.$kind"
                Values = $seen[$i].Split('/')[-1]
                # The API really spells it "occuredTime".
                Since  = Get-Field $statuses[$i] 'properties.occuredTime'
                Link   = Get-PortalLink $seen[$i]
            }
            New-ReportItem -Context $Context -Check $check @item
        }
    }
    catch {
        New-FailedCheckItem -Context $Context -Check $check -ErrorRecord $_ -Target $group
    }
}

if ($silent) {
    New-ReportItem -Context $Context -Check $check -Level Information -Id 'resource:no-signal' -Text 'Resource.NoSignal' -Values $silent, $total -Link 'https://portal.azure.com/#browse/resourcegroups'
}
