BeforeAll {
    Import-Module "$PSScriptRoot/../../shared/Shared.psd1"
    . "$PSScriptRoot/../../shared/tests/helpers/New-TestContext.ps1"

    $group = '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test'

    function Get-CheckResult($Name, $Replies, $Options = @{}) {
        $context = New-TestContext -Replies $Replies @Options
        Invoke-Check -Context $context -Name $Name -Path "$PSScriptRoot/../checks/$Name.ps1" 6>$null
    }
    function New-Reply($Url, $Body, $Status = 200) {
        @{ url = $Url; replies = @(@{ status = $Status; body = $Body }) }
    }
    function New-Resource($Type, $Name) {
        @{ id = "$group/providers/$Type/$Name"; name = $Name; type = $Type }
    }
    function New-GroupReply($Resources) {
        New-Reply '*/resourceGroups/rg-test?api-version=*' @{ id = $group }
        New-Reply '*/resourceGroups/rg-test/resources?*' @{ value = @($Resources) }
    }
    function Get-Shape($Result) {
        # "Level Text" of each item, easy to compare. The status comes first.
        $Result.Status
        $Result.Items | ForEach-Object { "$($_.Level): $($_.What)" }
    }
}

Describe 'Every check' {
    It '<_> is critical when access is refused' -ForEach 'ResourceHealth', 'AzureAlerts', 'AzureServiceHealth', 'Backups', 'KeyVaultExpirations', 'EntraCredentials', 'Pipelines', 'Microsoft365Health' {
        $result = Get-CheckResult $_ (New-Reply '*' @{} 403)
        $result.Status | Should -Be 'Failed'
        $result.Items[0].Level | Should -Be 'Critical'
        $result.Items[0].Action | Should -Match 'Access was refused'
    }
    It '<_> is critical when the service does not answer in time' -ForEach 'ResourceHealth', 'AzureAlerts', 'AzureServiceHealth', 'Backups', 'KeyVaultExpirations', 'EntraCredentials', 'Pipelines', 'Microsoft365Health' {
        $result = Get-CheckResult $_ @{ url = '*'; replies = @(@{ status = 0; problem = 'Timeout' }) }
        $result.Status | Should -Be 'Failed'
        $result.Items[0].Level | Should -Be 'Critical'
    }
    It '<_> is critical when the answer changes shape' -ForEach 'ResourceHealth', 'AzureAlerts', 'AzureServiceHealth', 'EntraCredentials', 'Pipelines', 'Microsoft365Health' {
        $result = Get-CheckResult $_ @((New-GroupReply @()), (New-Reply '*' @{ value = @(@{ surprise = 1 }) }))
        $result.Status | Should -Be 'Failed'
        $result.Items[0].Action | Should -Match 'not in the expected format'
    }
    It '<Check> is critical when its settings are empty, and names them' -ForEach @(
        @{ Check = 'ResourceHealth'; Missing = 'SubscriptionId, ResourceGroups' }
        @{ Check = 'AppAddresses'; Missing = 'Apps' }
        @{ Check = 'AzureAlerts'; Missing = 'SubscriptionId' }
        @{ Check = 'AzureServiceHealth'; Missing = 'SubscriptionId' }
        @{ Check = 'Backups'; Missing = 'SubscriptionId, ResourceGroups' }
        @{ Check = 'KeyVaultExpirations'; Missing = 'SubscriptionId, ResourceGroups' }
        @{ Check = 'Pipelines'; Missing = 'AzureDevOps.OrganizationUrl, AzureDevOps.Project' }
    ) {
        $empty = @{ SubscriptionId = ''; ResourceGroups = @(); Apps = @(); AzureDevOps = @{ OrganizationUrl = ''; Project = '' } }
        $result = Get-CheckResult $Check @() @{ Settings = $empty }
        $result.Status | Should -Be 'Failed'
        $result.Items.Count | Should -Be 1
        $result.Items[0].Level | Should -Be 'Critical'
        $result.Items[0].Action | Should -Be "A value is missing in the settings ($Missing). Complete the settings, or turn this check off."
    }
    It 'names only the setting that is empty' {
        $result = Get-CheckResult Backups @() @{ Settings = @{ SubscriptionId = '' } }
        $result.Items[0].Action | Should -Match '\(SubscriptionId\)'
    }
}

Describe 'ResourceHealth' {
    BeforeAll {
        function New-Health($State, $Reason = 'Unplanned', $Origin = 'Platform Initiated') {
            New-GroupReply (New-Resource 'Microsoft.Web/sites' 'app-1')
            New-Reply '*/availabilityStatuses?*' @{ value = @(@{
                        id         = "$group/providers/Microsoft.Web/sites/app-1/providers/Microsoft.ResourceHealth/availabilityStatuses/current"
                        properties = @{ availabilityState = $State; reasonType = $Reason; context = $Origin; occuredTime = '2027-01-12T03:00:00Z' }
                    })
            }
        }
    }
    It 'says nothing when all is available' { Get-Shape (Get-CheckResult ResourceHealth (New-Health Available)) | Should -Be 'Done' }
    It '<State>, <Origin>: <Expected>' -ForEach @(
        @{ State = 'Unavailable'; Origin = 'Platform Initiated'; Expected = 'Critical: app-1 is not available' }
        @{ State = 'Unavailable'; Origin = 'Customer Initiated'; Expected = 'Attention: app-1 was stopped by a person or an automation' }
        @{ State = 'Degraded'; Origin = 'Platform Initiated'; Expected = 'Attention: app-1 works with reduced quality' }
        @{ State = 'Unknown'; Origin = ''; Expected = 'Information: Azure does not know the state of app-1' }
    ) {
        Get-Shape (Get-CheckResult ResourceHealth (New-Health $State 'x' $Origin)) | Should -Be 'Done', $Expected
    }
    It 'shows since when, and a link to the resource' {
        $item = (Get-CheckResult ResourceHealth (New-Health Unavailable)).Items[0]
        $item.Since | Should -Be ([datetime]::new(2027, 1, 12, 3, 0, 0, [System.DateTimeKind]::Utc))
        $item.Link | Should -Be "https://portal.azure.com/#resource$group/providers/Microsoft.Web/sites/app-1"
    }
    It 'counts the resources that Azure does not follow' {
        $replies = @((New-GroupReply @((New-Resource 'Microsoft.Web/sites' 'app-1'), (New-Resource 'Microsoft.Network/x' 'n'))), (New-Health Available)[2])
        Get-Shape (Get-CheckResult ResourceHealth $replies) | Should -Be 'Done', 'Information: Resources without a health signal: 1 of 2'
    }
    It 'continues when one group is refused' {
        $replies = @((New-Reply '*/resourceGroups/rg-closed?*' @{} 403), (New-Health Unavailable)) | ForEach-Object { $_ }
        $result = Get-CheckResult ResourceHealth $replies @{ Settings = @{ ResourceGroups = 'rg-closed', 'rg-test' } }
        Get-Shape $result | Should -Be 'Failed', 'Critical: Check not completed: Resource health, rg-closed', 'Critical: app-1 is not available'
    }
}

Describe 'AppAddresses' {
    It '<Case>' -ForEach @(
        @{ Case = 'a good answer'; Tries = @(@{ status = 200 }); Expected = @() }
        @{ Case = 'an app that was sleeping'; Tries = @(@{ status = 0; problem = 'Timeout' }, @{ status = 200; durationMs = 900 }); Expected = 'Information: Shop was slow to start, then answered in 0.9 s' }
        @{ Case = 'an app that wakes slowly'; Tries = @(@{ status = 200; durationMs = 25000 }, @{ status = 200; durationMs = 400 }); Expected = 'Information: Shop was slow to start, then answered in 0.4 s' }
        @{ Case = 'an app that never answers'; Tries = @(@{ status = 0; problem = 'Timeout' }); Expected = 'Critical: Shop does not answer' }
        @{ Case = 'an app in error'; Tries = @(@{ status = 503 }); Expected = 'Critical: Shop answers with an error (HTTP 503)' }
        @{ Case = 'a missing page'; Tries = @(@{ status = 404 }); Expected = 'Attention: Shop gives an unexpected answer (HTTP 404, expected 200)' }
        @{ Case = 'an app that stays slow'; Tries = @(@{ status = 200; durationMs = 4200 }); Expected = 'Attention: Shop is slow: 4.2 s, limit 3 s' }
    ) {
        Get-Shape (Get-CheckResult AppAddresses @{ url = '*'; replies = $Tries }) | Should -Be (@('Done') + $Expected)
    }
    It 'tries exactly twice before bad news, once for good news' -ForEach @(@{ Status = 500; Count = 2 }, @{ Status = 200; Count = 1 }) {
        $context = New-TestContext -Replies (New-Reply '*' 'x' $Status)
        $null = Invoke-Check -Context $context -Name AppAddresses -Path "$PSScriptRoot/../checks/AppAddresses.ps1" 6>$null
        $context.DemoCalls['*'] | Should -Be $Count
    }
    It 'uses the limits of each app' {
        $app = @{ Name = 'Shop'; Address = 'https://shop.example.com/'; ExpectedStatus = 401; MaxSeconds = 10 }
        Get-Shape (Get-CheckResult AppAddresses @{ url = '*'; replies = @(@{ status = 401; durationMs = 9000 }) } @{ Settings = @{ Apps = @($app) } }) | Should -Be 'Done'
    }
}

Describe 'AzureAlerts' {
    BeforeAll {
        function New-Alert($Severity, $State = 'New', $Start = '2027-01-12T03:00:00Z') {
            @{ name = 'guid'; properties = @{ essentials = @{
                        severity = $Severity; alertState = $State; startDateTime = $Start; lastModifiedUserName = 'jane.doe@example.com'
                        alertRule = "$group/providers/microsoft.insights/metricAlerts/High CPU"; targetResource = "$group/x/vm-1"; targetResourceName = 'vm-1'
                    }
                }
            }
        }
        # The full address is required: without the dates, Azure hides alerts older than one day.
        $address = '*/providers/Microsoft.AlertsManagement/alerts?*monitorCondition=Fired&timeRange=30d*'
    }
    It '<Severity> is <Level>' -ForEach @(
        @{ Severity = 'Sev0'; Level = 'Critical' }, @{ Severity = 'Sev1'; Level = 'Critical' }, @{ Severity = 'Sev2'; Level = 'Attention' }
        @{ Severity = 'Sev3'; Level = 'Information' }, @{ Severity = 'Sev4'; Level = 'Information' }
    ) {
        $result = Get-CheckResult AzureAlerts (New-Reply $address @{ value = @(New-Alert $Severity) })
        Get-Shape $result | Should -Be 'Done', "${Level}: Active alert: High CPU, on vm-1 (severity $($Severity[-1]))"
    }
    It 'ignores a closed alert, and is fine without alerts' -ForEach @{ List = @() }, @{ List = 'closed' } {
        $alerts = @(if ($List) { New-Alert Sev0 Closed })
        Get-Shape (Get-CheckResult AzureAlerts (New-Reply $address @{ value = $alerts })) | Should -Be 'Done'
    }
    It 'groups the same alert, with the worst severity and the first date' {
        $result = Get-CheckResult AzureAlerts (New-Reply $address @{ value = @((New-Alert Sev2 New '2027-01-10T03:00:00Z'), (New-Alert Sev1)) })
        $result.Items.Count | Should -Be 1
        $result.Items[0].Level | Should -Be 'Critical'
        $result.Items[0].Since.Day | Should -Be 10
    }
}

Describe 'AzureServiceHealth' {
    BeforeAll {
        function New-Notice($Type = 'ServiceIssue', $Status = 'Active', $Regions = @('Canada Central')) {
            $impact = @(if ($Regions) { @{ impactedService = 'App Service'; impactedRegions = @($Regions | ForEach-Object { @{ impactedRegion = $_ } }) } })
            @{ name = 'ABC-123'; properties = @{ eventType = $Type; status = $Status; title = 'Something'; impactStartTime = '2027-01-01T00:00:00Z'; impact = $impact } }
        }
        # The date is required: without it, Azure hides problems that started more than three days ago.
        $address = '*/providers/Microsoft.ResourceHealth/events?*queryStartTime=10%2F14%2F2026'
    }
    It '<Type> is <Expected>' -ForEach @(
        @{ Type = 'ServiceIssue'; Expected = 'Critical: Azure problem: Something' }
        @{ Type = 'EmergingIssues'; Expected = 'Critical: Azure problem: Something' }
        @{ Type = 'HealthAdvisory'; Expected = 'Attention: Azure advice: Something' }
        @{ Type = 'SecurityAdvisory'; Expected = 'Attention: Azure advice: Something' }
        @{ Type = 'PlannedMaintenance'; Expected = 'Information: Azure maintenance: Something' }
        @{ Type = 'NewTypeOneDay'; Expected = 'Attention: Azure advice: Something' }
    ) {
        Get-Shape (Get-CheckResult AzureServiceHealth (New-Reply $address @{ value = @(New-Notice $Type) })) | Should -Be 'Done', $Expected
    }
    It 'shows the number when Azure hides the title of a security notice' {
        $notice = New-Notice SecurityAdvisory
        $notice.properties.title = $null
        Get-Shape (Get-CheckResult AzureServiceHealth (New-Reply $address @{ value = @($notice) })) | Should -Be 'Done', 'Attention: Azure advice: ABC-123'
    }
    It '<Case>: <Count> item(s)' -ForEach @(
        @{ Case = 'a problem in another region'; Notice = @{ Regions = @('West Europe') }; Count = 0 }
        @{ Case = 'a global problem'; Notice = @{ Regions = @('Global') }; Count = 1 }
        @{ Case = 'a problem without a region'; Notice = @{ Regions = @() }; Count = 1 }
        @{ Case = 'a problem in two regions'; Notice = @{ Regions = @('West Europe', 'canadacentral') }; Count = 1 }
        @{ Case = 'a problem that is over'; Notice = @{ Status = 'Resolved' }; Count = 0 }
    ) {
        (Get-CheckResult AzureServiceHealth (New-Reply $address @{ value = @(New-Notice @Notice) })).Items.Count | Should -Be $Count
    }
}

Describe 'Backups' {
    BeforeAll {
        $vault = New-Resource 'Microsoft.RecoveryServices/vaults' 'rsv-1'
        function New-Job($Status, $Start, $Name = 'vm-1', $Operation = 'Backup') {
            @{ name = 'guid'; properties = @{ entityFriendlyName = $Name; backupManagementType = 'AzureIaasVM'; operation = $Operation; status = $Status; startTime = $Start; endTime = $Start } }
        }
        function Get-BackupResult($Jobs, $Options = @{}) {
            Get-CheckResult Backups @((New-GroupReply $vault), (New-Reply '*/vaults/rsv-1/backupJobs?*filter=startTime%20eq*' @{ value = @($Jobs) })) $Options
        }
    }
    It '<Case>' -ForEach @(
        @{ Case = 'a good backup'; Jobs = @(, @('Completed', '2027-01-12T02:00:00Z')); Expected = @() }
        @{ Case = 'a failed backup'; Jobs = @(, @('Failed', '2027-01-12T02:00:00Z')); Expected = 'Critical: Backup failed: vm-1, in rsv-1' }
        @{ Case = 'a failure, then a success'; Jobs = @('Failed', '2027-01-12T02:00:00Z'), @('Completed', '2027-01-12T04:00:00Z'); Expected = 'Information: Backup failed, then succeeded: vm-1, in rsv-1' }
        @{ Case = 'a success, then a failure'; Jobs = @('Completed', '2027-01-12T02:00:00Z'), @('Failed', '2027-01-12T04:00:00Z'); Expected = 'Critical: Backup failed: vm-1, in rsv-1' }
        @{ Case = 'a failure and a new try not finished'; Jobs = @('Failed', '2027-01-12T02:00:00Z'), @('InProgress', '2027-01-12T04:00:00Z'); Expected = 'Critical: Backup failed: vm-1, in rsv-1' }
        @{ Case = 'a warning'; Jobs = @(, @('CompletedWithWarnings', '2027-01-12T02:00:00Z')); Expected = 'Attention: Backup with a warning: vm-1, in rsv-1 (CompletedWithWarnings)' }
        @{ Case = 'a failure before the period'; Jobs = @(, @('Failed', '2027-01-09T02:00:00Z')); Expected = 'Information: No backup finished in the period: rsv-1' }
        @{ Case = 'a restore that failed'; Jobs = @(, @('Failed', '2027-01-12T02:00:00Z', 'vm-1', 'Restore')); Expected = 'Information: No backup finished in the period: rsv-1' }
        @{ Case = 'no job at all'; Jobs = @(); Expected = 'Information: No backup finished in the period: rsv-1' }
    ) {
        $list = @(foreach ($job in $Jobs) { New-Job @job })
        Get-Shape (Get-BackupResult $list) | Should -Be (@('Done') + $Expected)
    }
    It 'keeps an open failure until a backup succeeds, even after 24 hours' {
        $state = New-PreviousState @{ id = "backup:$group/providers/microsoft.recoveryservices/vaults/rsv-1:azureiaasvm/vm-1".ToLowerInvariant(); since = '2027-01-09T02:00:00Z' }
        $result = Get-BackupResult (New-Job 'Failed' '2027-01-09T02:00:00Z') @{ PreviousState = $state }
        Get-Shape $result | Should -Be 'Done', 'Critical: Backup failed: vm-1, in rsv-1'
        $result.Items[0].Id | Should -Be $state.items[0].id
    }
    It 'shows the first failure of the series' {
        $jobs = (New-Job Completed '2027-01-11T11:00:00Z'), (New-Job Failed '2027-01-11T15:00:00Z'), (New-Job Failed '2027-01-12T02:00:00Z')
        (Get-BackupResult $jobs).Items[0].Since.Hour | Should -Be 15
    }
    It 'reads the newer kind of vault, where "<Status>" gives <Count> item(s)' -ForEach @(@{ Status = 'Succeeded'; Count = 0 }, @{ Status = 'Failed'; Count = 1 }) {
        $job = @{ properties = @{ backupInstanceFriendlyName = 'disk-1'; dataSourceType = 'Microsoft.Compute/disks'; operationCategory = 'Backup'; operation = 'Backup:full'; status = $Status; startTime = '2027-01-12T02:00:00Z' } }
        $replies = @((New-GroupReply (New-Resource 'Microsoft.DataProtection/backupVaults' 'bv-1')), (New-Reply '*/backupVaults/bv-1/backupJobs?*' @{ value = @($job) }))
        (Get-CheckResult Backups $replies).Items.Count | Should -Be $Count
    }
    It 'says when there is no vault' {
        Get-Shape (Get-CheckResult Backups (New-GroupReply @())) | Should -Be 'Done', 'Information: No backup vault in the chosen resource groups'
    }
    It 'continues when one vault is refused' {
        $replies = @(
            New-GroupReply @((New-Resource 'Microsoft.RecoveryServices/vaults' 'rsv-0'), $vault)
            New-Reply '*/vaults/rsv-0/*' @{} 403
            New-Reply '*/vaults/rsv-1/*' @{ value = @(New-Job Failed '2027-01-12T02:00:00Z') }
        )
        Get-Shape (Get-CheckResult Backups $replies) | Should -Be 'Failed', 'Critical: Check not completed: Backups, rsv-0', 'Critical: Backup failed: vm-1, in rsv-1'
    }
    It 'never asks Azure for more than 30 days' {
        $context = New-TestContext -Replies (New-GroupReply $vault) -PreviousState (New-PreviousState -Date '2026-06-01T00:00:00Z')
        Mock -ModuleName Shared Invoke-HttpGet { throw "asked $Uri" } -ParameterFilter { "$Uri" -like '*backupJobs*' }
        $null = Invoke-Check -Context $context -Name Backups -Path "$PSScriptRoot/../checks/Backups.ps1" 6>$null
        Should -Invoke -ModuleName Shared Invoke-HttpGet -ParameterFilter { $Uri.AbsoluteUri -like "*startTime%20eq%20%272026-12-13%2010%3A15%3A00%20AM%27*" }
    }
}

Describe 'KeyVaultExpirations' {
    BeforeAll {
        function New-Entry($Name, $Expires, $More = @{}, $Kind = 'secrets') {
            $attributes = @{ enabled = $true }
            if ($Expires) { $attributes.exp = [System.DateTimeOffset]::Parse($Expires, [cultureinfo]::InvariantCulture, 'AssumeUniversal').ToUnixTimeSeconds() }
            $entry = @{ id = "https://kv-1.vault.azure.net/$Kind/$Name"; attributes = $attributes }
            foreach ($key in $More.Keys) { $entry[$key] = $More[$key] }
            $entry
        }
        function Get-VaultResult($Secrets, $Certificates = @()) {
            # Only the two lists have an answer. Asking for a value would make the check fail.
            Get-CheckResult KeyVaultExpirations @(
                New-GroupReply (New-Resource 'Microsoft.KeyVault/vaults' 'kv-1')
                New-Reply 'https://kv-1.vault.azure.net/secrets?api-version=*' @{ value = @($Secrets); nextLink = $null }
                New-Reply 'https://kv-1.vault.azure.net/certificates?api-version=*' @{ value = @($Certificates) }
            )
        }
    }
    It 'a secret that expires on <Expires>: <Expected>' -ForEach @(
        @{ Expires = '2027-03-01'; Expected = @() }
        @{ Expires = '2027-02-01'; Expected = 'Attention: A secret expires soon: s1, in kv-1 (on 2027-01-31, days left: 19)' }
        @{ Expires = '2027-01-15T12:00:00'; Expected = 'Critical: A secret expires soon: s1, in kv-1 (on 2027-01-15, days left: 3)' }
        @{ Expires = '2027-01-10T12:00:00'; Expected = 'Critical: Expired secret: s1, in kv-1 (since 2027-01-10)' }
        @{ Expires = '2026-01-01'; Expected = 'Information: Expired for a long time in kv-1: 1' }
        @{ Expires = $null; Expected = 'Information: Secrets and certificates without an expiry date in kv-1: 1' }
    ) {
        Get-Shape (Get-VaultResult (New-Entry s1 $Expires)) | Should -Be (@('Done') + $Expected)
    }
    It 'counts a certificate once, and ignores what is turned off' {
        $secrets = (New-Entry c1 '2027-01-15' @{ managed = $true }), (New-Entry off '2027-01-15' @{ attributes = @{ enabled = $false; exp = 1799748600 } })
        $result = Get-VaultResult $secrets (New-Entry c1 '2027-01-15T12:00:00' @{} certificates)
        Get-Shape $result | Should -Be 'Done', 'Critical: A certificate expires soon: c1, in kv-1 (on 2027-01-15, days left: 3)'
    }
    It 'reads every page' {
        $next = 'https://kv-1.vault.azure.net/secrets?api-version=7.4&page=2'
        $replies = @(
            New-Reply $next @{ value = @(New-Entry s2 '2027-01-15') }
            New-GroupReply (New-Resource 'Microsoft.KeyVault/vaults' 'kv-1')
            New-Reply 'https://kv-1.vault.azure.net/secrets?*' @{ value = @(New-Entry s1 '2027-01-15'); nextLink = $next }
            New-Reply 'https://kv-1.vault.azure.net/certificates?*' @{ value = @() }
        )
        (Get-CheckResult KeyVaultExpirations $replies).Items.Count | Should -Be 2
    }
    It 'keeps what it found when the certificates are refused' {
        $replies = @(
            New-GroupReply (New-Resource 'Microsoft.KeyVault/vaults' 'kv-1')
            New-Reply 'https://kv-1.vault.azure.net/secrets?*' @{ value = @(New-Entry s1 '2027-01-15T12:00:00') }
            New-Reply 'https://kv-1.vault.azure.net/certificates?*' @{} 403
        )
        $result = Get-CheckResult KeyVaultExpirations $replies
        $result.Status | Should -Be 'Failed'
        $result.Items.Count | Should -Be 2
    }
}

Describe 'EntraCredentials' {
    BeforeAll {
        function Get-CredentialResult($Secrets, $Certificates = @()) {
            $number = 0
            $app = @{
                appId = 'app-1'; displayName = 'Payroll'
                passwordCredentials = @($Secrets | ForEach-Object { $number++; @{ keyId = "s$number"; endDateTime = $_; hint = 'Xy7'; secretText = $null } })
                keyCredentials = @($Certificates | ForEach-Object { $number++; @{ keyId = "c$number"; endDateTime = $_; key = 'KEYVALUE' } })
            }
            # The exact address: $select must never be added, it makes Graph return the keys.
            Get-CheckResult EntraCredentials (New-Reply 'https://graph.microsoft.com/v1.0/applications?$top=100' @{ value = @($app) })
        }
    }
    It '<Case>' -ForEach @(
        @{ Case = 'valid for a long time'; Secrets = @('2027-06-01T00:00:00Z'); Expected = @() }
        @{ Case = 'expires in three weeks'; Secrets = @('2027-02-01T12:00:00Z'); Expected = 'Attention: A secret of the Entra app Payroll expires soon (on 2027-02-01, days left: 20)' }
        @{ Case = 'expires in three days'; Secrets = @('2027-01-15T12:00:00Z'); Expected = 'Critical: A secret of the Entra app Payroll expires soon (on 2027-01-15, days left: 3)' }
        @{ Case = 'expired, nothing else valid'; Secrets = @('2027-01-10T12:00:00Z'); Expected = 'Critical: Expired secret of the Entra app Payroll (since 2027-01-10)' }
        @{ Case = 'expired, but replaced'; Secrets = @('2027-01-10T12:00:00Z', '2028-01-01T00:00:00Z'); Expected = 'Information: Expired Entra credentials that seem unused: 1' }
        @{ Case = 'expired long ago'; Secrets = @('2025-01-10T12:00:00Z'); Expected = 'Information: Expired Entra credentials that seem unused: 1' }
        @{ Case = 'no credential'; Secrets = @(); Expected = @() }
    ) {
        Get-Shape (Get-CredentialResult $Secrets) | Should -Be (@('Done') + $Expected)
    }
    It 'checks certificates and never shows a part of a secret or a key' {
        $result = Get-CredentialResult @('2027-01-15T12:00:00Z') @('2027-01-16T12:00:00Z')
        $result.Items.Count | Should -Be 2
        $result.Items[1].What | Should -Match '^A certificate'
        $result | ConvertTo-Json -Depth 5 | Should -Not -Match 'Xy7|KEYVALUE'
    }
}

Describe 'Pipelines' {
    BeforeAll {
        function New-Run($Result, $Finish = '2027-01-12T02:00:00Z', $Branch = 'refs/heads/main', $Id = 7, $Name = 'Deploy', $Reason = 'schedule') {
            @{
                id = 55; result = $Result; finishTime = $Finish; sourceBranch = $Branch; reason = $Reason; definition = @{ id = $Id; name = $Name }
                requestedFor = @{ displayName = 'Jane Doe'; uniqueName = 'jane.doe@example.com' }
            }
        }
        function Get-PipelineResult($Runs, $Options = @{}) {
            Get-CheckResult Pipelines @(
                New-Reply 'https://dev.azure.com/example/demo/_apis/build/definitions?*' @{ count = 1; value = @(@{ id = 7 }) }
                New-Reply 'https://dev.azure.com/example/demo/_apis/build/builds?*statusFilter=completed*minTime=2027-01-11T10%3A10%3A00Z*' @{ value = @($Runs) }
            ) $Options
        }
    }
    It '<Case>' -ForEach @(
        @{ Case = 'a good run'; Runs = @(, @('succeeded')); Expected = @() }
        @{ Case = 'a failed run'; Runs = @(, @('failed')); Expected = 'Attention: Pipeline failed: Deploy (main branch)' }
        @{ Case = 'a failure, then a success'; Runs = @('failed', '2027-01-12T01:00:00Z'), @('succeeded'); Expected = 'Information: Pipeline failed, then succeeded: Deploy (main branch)' }
        @{ Case = 'a failure, then a run stopped by hand'; Runs = @('failed', '2027-01-12T01:00:00Z'), @('canceled'); Expected = 'Attention: Pipeline failed: Deploy (main branch)' }
        @{ Case = 'a success with errors'; Runs = @(, @('partiallySucceeded')); Expected = 'Information: Pipeline succeeded with errors: Deploy (main branch)' }
        @{ Case = 'a failure hidden by another branch'; Runs = @('failed', '2027-01-12T01:00:00Z'), @('succeeded', '2027-01-12T02:00:00Z', 'refs/heads/jane-test'); Expected = 'Attention: Pipeline failed: Deploy (main branch)' }
        @{ Case = 'a failed pull request'; Runs = @(, @('failed', '2027-01-12T02:00:00Z', 'refs/pull/3/merge', 7, 'Deploy', 'pullRequest')); Expected = 'Information: Failed runs for pull requests: 1' }
        @{ Case = 'no run'; Runs = @(); Expected = @() }
    ) {
        $list = @(foreach ($run in $Runs) { New-Run @run })
        Get-Shape (Get-PipelineResult $list) | Should -Be (@('Done') + $Expected)
    }
    It 'does not report itself' {
        (Get-PipelineResult (New-Run failed) @{ OwnPipelineId = '7' }).Items.Count | Should -Be 0
    }
    It 'leaves out the pipelines chosen in the settings' {
        $devOps = @{ OrganizationUrl = 'https://dev.azure.com/example/'; Project = 'demo'; Ignore = @('Deploy') }
        (Get-PipelineResult (New-Run failed) @{ Settings = @{ AzureDevOps = $devOps } }).Items.Count | Should -Be 0
    }
    It 'shows no person and no branch name' {
        $result = Get-PipelineResult (New-Run failed '2027-01-12T02:00:00Z' 'refs/heads/jane-test')
        $result.Items[0].What | Should -Match 'another branch'
        $result | ConvertTo-Json -Depth 5 | Should -Not -Match 'jane'
    }
    It 'is critical when Azure DevOps shows no pipeline at all' {
        $result = Get-CheckResult Pipelines (New-Reply '*' @{ count = 0; value = @() })
        $result.Status | Should -Be 'Failed'
        $result.Items[0].Action | Should -Match 'missing permission'
    }
}

Describe 'Microsoft365Health' {
    BeforeAll {
        function New-M365Service($Status, $Classification = 'incident', $Name = 'Exchange Online') {
            $issue = @{ title = 'Mail is late'; classification = $Classification; isResolved = $false; startDateTime = '2027-01-12T01:00:00Z' }
            $past = @{ title = 'Old issue'; classification = 'incident'; isResolved = $true; startDateTime = '2026-01-12T01:00:00Z' }
            @{ service = $Name; status = $Status; issues = @($past, $issue) }
        }
        function Get-M365Result($Services, $Wanted = @()) {
            Get-CheckResult Microsoft365Health (New-Reply '*/healthOverviews?$expand=issues' @{ value = @($Services) }) @{ Settings = @{ Microsoft365 = @{ Services = $Wanted } } }
        }
    }
    It '<Status>, <Kind>: <Expected>' -ForEach @(
        @{ Status = 'serviceOperational'; Kind = 'incident'; Expected = @() }
        @{ Status = 'serviceInterruption'; Kind = 'incident'; Expected = 'Critical: Microsoft 365 interruption: Exchange Online. Mail is late' }
        @{ Status = 'serviceInterruption'; Kind = 'advisory'; Expected = 'Critical: Microsoft 365 interruption: Exchange Online. Mail is late' }
        @{ Status = 'serviceDegradation'; Kind = 'incident'; Expected = 'Attention: Microsoft 365 problem: Exchange Online. Mail is late' }
        @{ Status = 'serviceDegradation'; Kind = 'advisory'; Expected = 'Information: Microsoft 365 advice: Exchange Online. Mail is late' }
        @{ Status = 'restoringService'; Kind = 'incident'; Expected = 'Information: Microsoft 365 advice: Exchange Online. Mail is late' }
        @{ Status = 'newWordOneDay'; Kind = 'incident'; Expected = 'Attention: Microsoft 365 problem: Exchange Online. Mail is late' }
    ) {
        Get-Shape (Get-M365Result (New-M365Service $Status $Kind)) | Should -Be (@('Done') + $Expected)
    }
    It 'follows only the chosen services' {
        $services = (New-M365Service serviceInterruption), (New-M365Service serviceOperational incident 'Microsoft Teams')
        Get-Shape (Get-M365Result $services 'Microsoft Teams') | Should -Be 'Done'
    }
    It 'shows the state when Microsoft gives no title' {
        Get-Shape (Get-M365Result @{ service = 'Microsoft Teams'; status = 'investigating'; issues = @() }) | Should -Be 'Done', 'Attention: Microsoft 365 problem: Microsoft Teams. investigating'
    }
    It 'is critical when a chosen service does not exist, or when the list is empty' {
        (Get-M365Result (New-M365Service serviceOperational) 'Exchnage').Status | Should -Be 'Failed'
        (Get-M365Result @()).Status | Should -Be 'Failed'
    }
}
