function Get-SentinelAlert {
    <#
    .SYNOPSIS
        Reads the incidents of a Sentinel workspace that is still in the Azure portal.
    .DESCRIPTION
        Without users and devices. The list of alerts of an incident needs a POST request, and the
        address of the log queries is not accepted by Invoke-ReadOnlyRequest.
        An incident written by Microsoft XDR is a copy of a Defender incident, with its number.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)] [object] $Context)

    $place = $Context.Settings.Sentinel
    $address = "https://management.azure.com/subscriptions/$($place.SubscriptionId)/resourceGroups/$($place.ResourceGroup)/providers/Microsoft.OperationalInsights/workspaces/$($place.Workspace)/providers/Microsoft.SecurityInsights/incidents?api-version=2024-09-01"
    $since = $Context.Now.AddDays(- $Context.Settings.Limits.HistoryDays).ToString('yyyy-MM-ddTHH:mm:ssZ', [cultureinfo]::InvariantCulture)

    foreach ($filter in "properties/status eq 'New'", "properties/status eq 'Active'", "properties/createdTimeUtc ge $since") {
        Invoke-ReadOnlyRequest -Context $Context -Service Azure -Uri "$address&`$filter=$filter" -All | ForEach-Object {
            $isCopy = (Get-Field $_ 'properties.providerName') -in 'Microsoft XDR', 'Microsoft 365 Defender'
            $alert = @{
                Id             = Get-Field $_ 'name'
                Title          = Get-Field $_ 'properties.title'
                Severity       = Get-Field $_ 'properties.severity'
                Open           = (Get-Field $_ 'properties.status') -ne 'Closed'
                Verdict        = Get-Field $_ 'properties.classification'
                Product        = 'microsoftSentinel'
                Detector       = @(Get-Field $_ 'properties.relatedAnalyticRuleIds' | Where-Object { $_ } | Sort-Object) -join ','
                Categories     = @(Get-Field $_ 'properties.additionalData.tactics' | Where-Object { $_ })
                Created        = Get-Field $_ 'properties.createdTimeUtc'
                IncidentNumber = if ($isCopy) { Get-Field $_ 'properties.providerIncidentId' }
                IsCopy         = $isCopy
                Link           = Get-Field $_ 'properties.incidentUrl'
            }
            New-AlertRecord -Context $Context -Source Sentinel @alert
        }
    }
}
