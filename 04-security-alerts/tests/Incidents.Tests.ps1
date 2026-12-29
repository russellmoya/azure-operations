# Grouping, context and score, with attempts to abuse them.
BeforeAll {
    Import-Module "$PSScriptRoot/../../shared/Shared.psd1"
    Import-Module "$PSScriptRoot/../functions/SecurityAlerts.psm1"
    . "$PSScriptRoot/New-AlertContext.ps1"
    $context = New-AlertContext
    function Get-Rule($Incident) { $Incident.Reasons | ForEach-Object Rule }
}

Describe 'Grouping' {
    It 'joins alerts about the same <Case>' -ForEach @(
        @{ Case = 'user'; Make = { New-User 1 } }
        @{ Case = 'device'; Make = { New-Device 1 } }
        @{ Case = 'address'; Make = { New-Address '203.0.113.5' 'CA' } }
    ) {
        $alerts = @(New-TestAlert $context @(& $Make) 5 -Title 'A'; New-TestAlert $context @(& $Make) 1 -Title 'B')
        @(Get-TestIncident $context $alerts) | Should -HaveCount 1
    }
    It 'keeps apart alerts with nothing in common' {
        $alerts = @(New-TestAlert $context @(New-User 1); New-TestAlert $context @(New-User 2); New-TestAlert $context)
        @(Get-TestIncident $context $alerts) | Should -HaveCount 3
    }
    It 'does not join alerts with more than 72 hours between them' {
        $far = @(New-TestAlert $context @(New-User 1) 100; New-TestAlert $context @(New-User 1) 1)
        @(Get-TestIncident $context $far) | Should -HaveCount 2
        $chain = $far + (New-TestAlert $context @(New-User 1) 50)
        @(Get-TestIncident $context $chain) | Should -HaveCount 1
    }
    It 'never joins two people because of <Case>' -ForEach @(
        @{ Case = 'the company address'; Address = '192.0.2.10' }
        @{ Case = 'a home address'; Address = '192.168.1.10' }
        @{ Case = 'a private IPv6 address'; Address = 'fe80::1' }
        @{ Case = 'a private address written as IPv6'; Address = '::ffff:10.0.0.5' }
    ) {
        $alerts = @(New-TestAlert $context @((New-User 1), (New-Address $Address)); New-TestAlert $context @((New-User 2), (New-Address $Address)))
        @(Get-TestIncident $context $alerts) | Should -HaveCount 2
    }
    It 'ignores the accounts of Windows itself, by number and not by name' {
        $system = [pscustomobject]@{ '@odata.type' = '#x.userEvidence'; userAccount = [pscustomobject]@{ accountName = 'SYSTEM'; domainName = 'NT AUTHORITY'; userSid = 'S-1-5-18' } }
        (New-TestAlert $context @($system)).Entities | Should -BeNullOrEmpty
        $fake = [pscustomobject]@{ '@odata.type' = '#x.userEvidence'; userAccount = [pscustomobject]@{ accountName = 'SYSTEM'; userPrincipalName = 'system@example.com'; azureAdUserId = Get-Id 5 } }
        (New-TestAlert $context @($fake)).Entities | Should -HaveCount 1
    }
    It 'recognises a user by the sign-in name when the number is missing' {
        $mail = [pscustomobject]@{ '@odata.type' = '#x.analyzedMessageEvidence'; recipientEmailAddress = 'Person1@example.com' }
        $alerts = @(New-TestAlert $context @(New-User 1); New-TestAlert $context @($mail))
        $incident = @(Get-TestIncident $context $alerts)
        $incident | Should -HaveCount 1
        $incident[0].Users | Should -HaveCount 1
    }
    It 'a device with a copied name does not become the other device' {
        $alerts = @(New-TestAlert $context @(New-Device 1 'finance'); New-TestAlert $context @(New-Device 2 'finance'))
        @(Get-TestIncident $context $alerts) | Should -HaveCount 2
    }
    It 'a local account name without a domain links nothing' {
        $local = [pscustomobject]@{ '@odata.type' = '#x.userEvidence'; userAccount = [pscustomobject]@{ accountName = 'administrator' } }
        $alerts = @(New-TestAlert $context @($local); New-TestAlert $context @($local))
        @(Get-TestIncident $context $alerts) | Should -HaveCount 2
    }
    It 'a widely shared device does not hide a real alert in a giant incident' {
        $alerts = @(1..12 | ForEach-Object { New-TestAlert $context @((New-User $_), (New-Device 50)) -Title 'Noise' }; New-TestAlert $context @((New-User 20), (New-Device 50)) -Title 'Ransomware' -Severity high)
        $incidents = @(Get-TestIncident $context $alerts)
        $incidents | Should -HaveCount 2
        @($incidents | Where-Object { $_.Alerts.Count -eq 12 }) | Should -HaveCount 1
        $incidents.IsWide | Should -Be $true, $true
    }
    It 'one password attack on many users is one incident' {
        $alerts = @(1..30 | ForEach-Object { New-TestAlert $context @((New-User $_), (New-Address '203.0.113.9' 'BR')) -Title 'Password spray' })
        @(Get-TestIncident $context $alerts) | Should -HaveCount 1
    }
    It 'attaches a Sentinel copy by the Defender number, without counting it as a second product' {
        $alerts = @(New-TestAlert $context @(New-User 1) -Incident 77; New-TestAlert $context -Source Sentinel -Product microsoftSentinel -Incident 77 -IsCopy $true)
        $incident = @(Get-TestIncident $context $alerts)
        $incident | Should -HaveCount 1
        Get-Rule $incident[0] | Should -Not -Contain 'SeveralProducts'
    }
    It 'shows duplicates on one line, and never hides a more severe one' {
        $alerts = @(1..3 | ForEach-Object { New-TestAlert $context @(New-User 1) $_ -Severity low }; New-TestAlert $context @(New-User 1) -Severity high)
        $incident = @(Get-TestIncident $context $alerts)[0]
        $lines = @(Get-AlertLine -Context $context -Incident $incident -Aliases @{ ByKey = @{}; Names = @() })
        $lines | Should -HaveCount 2
        $lines[0].Severity | Should -Be 'High'
        $lines[1].Count | Should -Be 3
        $lines[1].Links | Sort-Object -Unique | Should -HaveCount 3
    }
    It 'counts an alert received twice once, and keeps those without a number' {
        $one = New-TestAlert $context
        $none = @(New-TestAlert $context; New-TestAlert $context)
        $none | ForEach-Object { $_.Id = '' }
        @(Merge-AlertList -Alerts (@($one, $one) + $none)) | Should -HaveCount 3
    }
    It 'finds an alert that would be lost' {
        $alerts = @(New-TestAlert $context; New-TestAlert $context)
        $incidents = @(New-Incident -Alerts $alerts[0])
        @(Find-MissingAlert -Alerts $alerts -Incidents $incidents).Id | Should -Be $alerts[1].Id
    }
}

Describe 'Rules that raise the score' {
    It 'severity <Severity> alone gives <Score>, <Level>' -ForEach @(
        @{ Severity = 'high'; Score = 60; Level = 'Critical' }
        @{ Severity = 'medium'; Score = 30; Level = 'Attention' }
        @{ Severity = 'low'; Score = 15; Level = 'Information' }
        @{ Severity = 'informational'; Score = 5; Level = 'Information' }
        @{ Severity = 'somethingNew'; Score = 30; Level = 'Attention' }
    ) {
        $incident = Get-TestIncident $context @(New-TestAlert $context -Severity $Severity)
        $incident.Score | Should -Be $Score
        $incident.Level | Should -Be $Level
    }
    It 'a sensitive account makes a medium alert urgent, from a role or from the settings' {
        $alert = New-TestAlert $context @(New-User 1)
        (Get-TestIncident $context @($alert) (New-SourceSet 1 -Admins (Get-Id 1))).Level | Should -Be 'Critical'
        $listed = New-AlertContext -Settings @{ SensitiveAccounts = @(Get-Id 1) }
        (Get-TestIncident $listed @($alert) (New-SourceSet 1)).Level | Should -Be 'Critical'
    }
    It 'sees an unusual country and a new device' {
        $alert = New-TestAlert $context @((New-User 1), (New-Address '203.0.113.5' 'NL'), (New-Device 9))
        $rules = Get-Rule (Get-TestIncident $context @($alert) (New-SourceSet 1))
        $rules | Should -Contain 'UnusualCountry'
        $rules | Should -Contain 'NewDevice'
    }
    It 'accepts the usual country, also when it is written UK or GB' {
        $alert = New-TestAlert $context @((New-User 1), (New-Address '203.0.113.5' 'UK'), (New-Device 1))
        $facts = (Get-TestIncident $context @($alert) (New-SourceSet 1 -Country 'GB')).Facts
        $facts.Country | Should -Be 'Usual'
        $facts.Device | Should -Be 'Known'
    }
    It 'sees a recent change, also after the first alert, but not an old one' {
        $alert = New-TestAlert $context @(New-User 1) -HoursAgo 48
        $after = [pscustomobject]@{ Kind = 'SignInMethod'; Date = $context.Now.AddHours(-1) }
        $old = [pscustomobject]@{ Kind = 'Password'; Date = $context.Now.AddDays(-15) }
        Get-Rule (Get-TestIncident $context @($alert) (New-SourceSet 1 -Changes $after)) | Should -Contain 'RecentChange'
        (Get-TestIncident $context @($alert) (New-SourceSet 1 -Changes $old)).Facts.Change | Should -Be 'None'
    }
    It 'counts products, different alerts and users' {
        $address = New-Address '203.0.113.5' 'CA'
        $alerts = @(1..3 | ForEach-Object { New-TestAlert $context @((New-User $_), $address) -Title "Alert $_" -Product @('microsoftDefenderForEndpoint', 'microsoftSentinel')[$_ % 2] })
        $rules = Get-Rule (Get-TestIncident $context $alerts (New-SourceSet 1, 2, 3))
        $rules | Should -Contain 'SeveralProducts'
        $rules | Should -Contain 'SeveralAlerts'
        $rules | Should -Contain 'SeveralUsers'
    }
    It 'the score is always the sum of the reasons shown' {
        $alert = New-TestAlert $context @((New-User 1), (New-Address '203.0.113.5' 'NL')) -Severity high
        $incident = Get-TestIncident $context @($alert) (New-SourceSet 1 -Admins (Get-Id 1))
        ($incident.Reasons | Measure-Object Points -Sum).Sum | Should -Be $incident.Score
    }
}

Describe 'The rule that lowers the score' {
    BeforeAll {
        function New-Past($Days, $Evidence, $Verdict = 'falsePositive', $Title = 'Scan') {
            foreach ($day in $Days) { New-TestAlert $context $Evidence (24 * $day) -Title $Title -Verdict $Verdict -Open $false }
        }
        $device = @(New-Device 1)
        $open = New-TestAlert $context $device -Title 'Scan'
    }
    It 'applies after 3 different days, and says why' {
        $incident = Get-TestIncident $context (@($open) + (New-Past (10, 20, 30) $device))
        $incident.Score | Should -Be 5
        Get-Rule $incident | Should -Be 'Severity.Medium', 'PastHarmless'
    }
    It 'never takes a high alert below "to look at"' {
        $high = New-TestAlert $context $device -Title 'Scan' -Severity high
        (Get-TestIncident $context (@($high) + (New-Past (10, 20, 30) $device))).Level | Should -Be 'Attention'
    }
    It 'does not apply: <Case>' -ForEach @(
        @{ Case = '3 alerts closed on the same day'; Past = { New-Past (10, 10.1, 10.2) $device } }
        @{ Case = 'closed without a decision'; Past = { New-Past (10, 20, 30) $device 'unknown' } }
        @{ Case = 'one of them was a real attack'; Past = { New-Past (10, 20, 30) $device; New-Past 40 $device 'truePositive' } }
        @{ Case = 'another title'; Past = { New-Past (10, 20, 30) $device -Title 'Other' } }
        @{ Case = 'another device'; Past = { New-Past (10, 20, 30) @(New-Device 2) } }
    ) {
        (Get-TestIncident $context (@($open) + (& $Past))).Score | Should -BeGreaterOrEqual 30
    }
    It 'does not apply if one alert of the incident has no harmless past' {
        $alerts = @($open; New-TestAlert $context $device -Title 'Malware') + (New-Past (10, 20, 30) $device)
        (Get-TestIncident $context $alerts).Score | Should -Be 30
    }
    It 'does not apply from a new address or a new device' {
        $evidence = @((New-User 1), (New-Address '203.0.113.5' 'CA'), (New-Device 1))
        $past = New-Past (10, 20, 30) $evidence
        $same = New-TestAlert $context $evidence -Title 'Scan'
        (Get-TestIncident $context (@($same) + $past) (New-SourceSet 1)).Score | Should -Be 5
        $address = New-TestAlert $context @((New-User 1), (New-Address '203.0.113.66' 'CA'), (New-Device 1)) -Title 'Scan'
        (Get-TestIncident $context (@($address) + $past) (New-SourceSet 1)).Score | Should -Be 30
    }
    It 'does not apply for a sensitive account' {
        $evidence = @(New-User 1)
        $alert = New-TestAlert $context $evidence -Title 'Scan'
        (Get-TestIncident $context (@($alert) + (New-Past (10, 20, 30) $evidence)) (New-SourceSet 1 -Admins (Get-Id 1))).Score | Should -Be 60
    }
    It 'does not apply when <_> could not be read' -ForEach 'Defender', 'Sentinel', 'Roles', 'EligibleRoles', 'SignIns', 'Changes' {
        $evidence = @((New-User 1), (New-Address '203.0.113.5' 'CA'), (New-Device 1))
        $alert = New-TestAlert $context $evidence -Title 'Scan'
        $sources = New-SourceSet 1 -Status @{ $_ = 'Failed' }
        if ($_ -in 'SignIns', 'Changes') { $sources[$_].Data = @() }
        (Get-TestIncident $context (@($alert) + (New-Past (10, 20, 30) $evidence)) $sources).Score | Should -Be 30
    }
    It 'an attacker cannot make a country usual: <Case>' -ForEach @(
        @{ Case = '3 sign-ins on one day'; Days = 10, 10.01, 10.02 }
        @{ Case = 'sign-ins just before the alert'; Days = 1, 2, 3 }
    ) {
        $alert = New-TestAlert $context @((New-User 1), (New-Address '203.0.113.5' 'NL'))
        (Get-TestIncident $context @($alert) (New-SourceSet 1 -Usual $Days -Country 'NL')).Facts.Country | Should -Not -Be 'Usual'
    }
    It 'a user without an Entra number is not "not sensitive"' {
        $mail = [pscustomobject]@{ '@odata.type' = '#x.analyzedMessageEvidence'; recipientEmailAddress = 'nobody@example.com' }
        (Get-TestIncident $context @(New-TestAlert $context @($mail))).Facts.Sensitive | Should -Be 'NotVerified'
    }
}

Describe 'Kind of an incident' {
    It '<Product> with <Category> is <Kind>' -ForEach @(
        @{ Product = 'microsoftDefenderForEndpoint'; Category = 'CredentialAccess'; Kind = 'Device' }
        @{ Product = 'microsoftDefenderForOffice365'; Category = 'InitialAccess'; Kind = 'Mail' }
        @{ Product = 'azureAdIdentityProtection'; Category = ''; Kind = 'Account' }
        @{ Product = 'microsoftSentinel'; Category = 'PrivilegeEscalation'; Kind = 'Admin' }
        @{ Product = 'microsoftDefenderForCloudApps'; Category = 'Exfiltration'; Kind = 'Data' }
        @{ Product = 'microsoftDefenderForCloud'; Category = 'Persistence'; Kind = 'Cloud' }
        @{ Product = ''; Category = 'NewCategory'; Kind = 'Other' }
    ) {
        (Get-TestIncident $context @(New-TestAlert $context -Product $Product -Category $Category)).Kind | Should -Be $Kind
    }
    It 'comes from the most severe alert' {
        $alerts = @(New-TestAlert $context @(New-User 1) -Severity low -Product microsoftDefenderForOffice365; New-TestAlert $context @(New-User 1) -Severity high)
        (Get-TestIncident $context $alerts).Kind | Should -Be 'Device'
    }
}
