<#
.SYNOPSIS
    4. Backups that failed, in the two kinds of Azure backup vaults.
#>
[CmdletBinding()]
param([Parameter(Mandatory)] [object] $Context)

$check = 'Backups'
if (-not $Context.Settings.ResourceGroups) { Stop-Check -Reason NothingConfigured }

$recovery = 'Microsoft.RecoveryServices/vaults'
$protection = 'Microsoft.DataProtection/backupVaults'
$since = Get-LookBack -Context $Context -Check $check
$vaults = @()
$allGroupsRead = $true

foreach ($group in $Context.Settings.ResourceGroups) {
    try { $vaults += @(Get-GroupResource -Context $Context -Group $group | Where-Object { $_.type -in $recovery, $protection }) }
    catch {
        $allGroupsRead = $false
        New-FailedCheckItem -Context $Context -Check $check -ErrorRecord $_ -Target $group
    }
}
if (-not $vaults -and $allGroupsRead) {
    New-ReportItem -Context $Context -Check $check -Level Information -Id 'backup:no-vault' -Text 'Backup.NoVault' -Link 'https://portal.azure.com/#browse/Microsoft.RecoveryServices%2Fvaults'
}

foreach ($vault in $vaults) {
    $link = Get-PortalLink $vault.id
    try {
        if ($vault.type -eq $recovery) {
            # Start one day earlier, for a long backup that ended in the period. Azure refuses more than 30 days.
            $from = $since.AddDays(-1)
            $oldest = $Context.Now.AddDays(-30).AddMinutes(5)
            if ($from -lt $oldest) { $from = $oldest }
            $dates = $from, $Context.Now | ForEach-Object { $_.ToString('yyyy-MM-dd hh:mm:ss tt', [cultureinfo]::InvariantCulture) }
            $filter = [uri]::EscapeDataString("startTime eq '$($dates[0])' and endTime eq '$($dates[1])'")
            $uri = "https://management.azure.com$($vault.id)/backupJobs?api-version=2025-02-01&`$filter=$filter"
        }
        else {
            $uri = "https://management.azure.com$($vault.id)/backupJobs?api-version=2025-01-01"
        }

        $jobs = foreach ($job in Invoke-ReadOnlyRequest -Context $Context -Service Azure -Uri $uri -All) {
            $operation = (Get-Field $job 'properties.operationCategory') ?? (Get-Field $job 'properties.operation' -Required)
            if ($operation -ne 'Backup') { continue }

            $status = Get-Field $job 'properties.status' -Required
            $result = switch ($status) {
                { $_ -in 'Completed', 'Succeeded' } { 'Good'; break }
                'Failed' { 'Failed'; break }
                { $_ -in 'InProgress', 'Started', 'Cancelling', 'Paused' } { 'Running'; break }
                # Completed with warnings, cancelled, or a word that Azure adds one day.
                default { 'Partial' }
            }
            $start = ConvertTo-UtcDate (Get-Field $job 'properties.startTime' -Required)
            $end = (ConvertTo-UtcDate (Get-Field $job 'properties.endTime')) ?? $start
            if ($result -eq 'Running' -or $end -lt $since) { continue }

            $name = (Get-Field $job 'properties.entityFriendlyName') ?? (Get-Field $job 'properties.backupInstanceFriendlyName') ?? (Get-Field $job 'properties.dataSourceName' -Required)
            $type = (Get-Field $job 'properties.backupManagementType') ?? (Get-Field $job 'properties.dataSourceType')
            [pscustomobject]@{ Key = "$type/$name"; Name = $name; Status = $status; Result = $result; Start = $start }
        }

        if (-not $jobs) {
            New-ReportItem -Context $Context -Check $check -Level Information -Id "backup:$($vault.id):no-job" -Text 'Backup.NoJob' -Values $vault.name -Link $link
        }

        foreach ($protected in $jobs | Group-Object Key) {
            $history = @($protected.Group | Sort-Object Start)
            $last = $history[-1]
            $item = @{ Id = "backup:$($vault.id):$($protected.Name)"; Link = $link; Since = $last.Start; Values = $last.Name, $vault.name }
            if ($last.Result -eq 'Failed') {
                # "Since" is the first failure after the last good backup.
                for ($i = $history.Count - 1; $i -ge 0 -and $history[$i].Result -eq 'Failed'; $i--) { $item.Since = $history[$i].Start }
                New-ReportItem -Context $Context -Check $check -Level Critical -Text 'Backup.Failed' @item
            }
            elseif ($last.Result -eq 'Partial') {
                $item.Values += $last.Status
                New-ReportItem -Context $Context -Check $check -Level Attention -Text 'Backup.Partial' @item
            }
            elseif ($history.Result -contains 'Failed') {
                New-ReportItem -Context $Context -Check $check -Level Information -Text 'Backup.Recovered' @item
            }
        }
    }
    catch {
        New-FailedCheckItem -Context $Context -Check $check -ErrorRecord $_ -Target $vault.name -Link $link
    }
}
