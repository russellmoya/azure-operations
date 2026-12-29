function Get-DefenderAlert {
    <#
    .SYNOPSIS
        Reads the alerts of Microsoft Defender, and of the Sentinel workspaces connected to its portal.
    .DESCRIPTION
        Open alerts are read by status, without a date: an old one that is still open must not
        disappear. Closed ones are read by date, to find similar cases.
        An alert is open unless Defender says "resolved", also with a status that we do not know.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)] [object] $Context)

    $since = $Context.Now.AddDays(- $Context.Settings.Limits.HistoryDays).ToString('yyyy-MM-ddTHH:mm:ssZ', [cultureinfo]::InvariantCulture)
    $products = $Context.Settings.Rules.Products
    $unreadable = 0
    foreach ($filter in "status eq 'new'", "status eq 'inProgress'", "createdDateTime ge $since") {
        Invoke-ReadOnlyRequest -Context $Context -Service Graph -Uri "https://graph.microsoft.com/v1.0/security/alerts_v2?`$filter=$filter&`$top=100" -All | ForEach-Object {
            # Graph can answer "unknownFutureValue" for a recent product. Its name is then the only source.
            $product = [string](Get-Field $_ 'serviceSource')
            if (-not $products.ContainsKey($product)) {
                $name = Get-Field $_ 'productName'
                $product = [string]($products.Keys | Where-Object { $products[$_].Name -eq $name } | Select-Object -First 1)
            }
            $evidence = @(Get-Field $_ 'evidence' | Where-Object { $_ })
            $readable = @($evidence | Where-Object { $_.PSObject.Properties['@odata.type'] })
            $unreadable += $evidence.Count - $readable.Count
            $alert = @{
                Id             = Get-Field $_ 'id'
                Title          = Get-Field $_ 'title'
                Severity       = Get-Field $_ 'severity'
                Open           = (Get-Field $_ 'status') -ne 'resolved'
                Verdict        = Get-Field $_ 'classification'
                Product        = $product
                Detector       = Get-Field $_ 'detectorId'
                Categories     = @((Get-Field $_ 'categories') ?? (Get-Field $_ 'category') | Where-Object { $_ })
                Created        = Get-Field $_ 'createdDateTime'
                IncidentNumber = Get-Field $_ 'incidentId'
                Entities       = @(Get-AlertEntity -Context $Context -Evidence $readable)
                Link           = Get-Field $_ 'alertWebUrl'
            }
            New-AlertRecord -Context $Context -Source Defender @alert
        }
    }
    # Every alert is kept, but a user or a device may be missing: the report must say so.
    if ($unreadable) { Stop-Check -Reason UnexpectedAnswer -Detail 'evidence without a type' }
}
