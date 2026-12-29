<#
.SYNOPSIS
    7. Health of the Microsoft 365 services, as announced by Microsoft.
#>
[CmdletBinding()]
param([Parameter(Mandatory)] [object] $Context)

$check = 'Microsoft365Health'
$fine = 'serviceOperational', 'serviceRestored', 'falsePositive', 'postIncidentReviewPublished', 'resolved', 'resolvedExternal'
$recovering = 'restoringService', 'verifyingService', 'extendedRecovery', 'mitigated', 'mitigatedExternal'

$services = @(Invoke-ReadOnlyRequest -Context $Context -Service Graph -Uri 'https://graph.microsoft.com/v1.0/admin/serviceAnnouncement/healthOverviews?$expand=issues' -All)
if (-not $services) { Stop-Check -Reason NothingVisible }

$wanted = @($Context.Settings.Microsoft365.Services)
foreach ($service in $services) {
    $name = Get-Field $service 'service' -Required
    if ($wanted -and $name -notin $wanted) { continue }

    $status = Get-Field $service 'status' -Required
    if ($status -in $fine) { continue }

    $issues = @(Get-Field $service 'issues' | Where-Object { $_ -and -not (Get-Field $_ 'isResolved') } | Sort-Object { ConvertTo-UtcDate (Get-Field $_ 'startDateTime') })
    $onlyAdvice = $issues.Count -and -not @($issues | Where-Object { (Get-Field $_ 'classification') -ne 'advisory' })

    $level, $text = if ($status -eq 'serviceInterruption') { 'Critical', 'M365.Down' }
    elseif ($status -in $recovering -or $onlyAdvice) { 'Information', 'M365.Advisory' }
    else { 'Attention', 'M365.Degraded' }

    $item = @{
        Level  = $level
        Id     = "m365:$name"
        Text   = $text
        Values = $name, ((Get-Field ($issues | Select-Object -First 1) 'title') ?? $status)
        Since  = if ($issues) { Get-Field $issues[0] 'startDateTime' }
        Link   = 'https://admin.microsoft.com/#/servicehealth'
    }
    New-ReportItem -Context $Context -Check $check @item
}

# A wrong name in the settings would otherwise be ignored in silence.
$names = @($services | ForEach-Object { Get-Field $_ 'service' })
foreach ($name in $wanted | Where-Object { $_ -notin $names }) { Stop-Check -Reason NotFound -Detail $name }
