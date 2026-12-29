# Reading: refused, no answer, empty and incomplete answers.
BeforeAll {
    Import-Module "$PSScriptRoot/../../shared/Shared.psd1"
    Import-Module "$PSScriptRoot/../functions/SecurityAlerts.psm1"
    . "$PSScriptRoot/New-AlertContext.ps1"

    function New-Reply($Url, $Value, $Status = 200) { @{ url = $Url; replies = @(@{ status = $Status; body = @{ value = @($Value) } }) } }
    function Read-Test($Name, $Replies, $Users = @()) {
        Read-AlertSource -Context (New-AlertContext -Replies $Replies) -Name $Name -Users $Users 6>$null
    }
    function New-RawAlert($Id, $Fields = @{}) {
        $alert = @{ id = $Id; title = 'Title'; severity = 'low'; status = 'new'; createdDateTime = '2027-01-12T10:00:00Z'; serviceSource = 'microsoftDefenderForEndpoint'; evidence = @() }
        foreach ($key in $Fields.Keys) { $alert[$key] = $Fields[$key] }
        $alert
    }
}

Describe 'Every source' {
    It '<_> is critical when access is refused' -ForEach 'Defender', 'Sentinel', 'Roles', 'EligibleRoles', 'SignIns', 'Changes' {
        $result = Read-Test $_ (New-Reply '*' @() 403) (Get-Id 1)
        $result.Status | Should -Be 'Failed'
        $result.Item.Level | Should -Be 'Critical'
        $result.Item.Action | Should -Match 'Access was refused'
    }
    It '<_> is critical when the service does not answer' -ForEach 'Defender', 'Sentinel', 'Roles', 'EligibleRoles', 'SignIns', 'Changes' {
        (Read-Test $_ @{ url = '*'; replies = @(@{ status = 0; problem = 'Timeout' }) } (Get-Id 1)).Item.Action | Should -Match 'too long'
    }
    It '<_> is critical when it shows nothing' -ForEach 'Defender', 'Sentinel', 'Roles' {
        (Read-Test $_ (New-Reply '*' @())).Item.Action | Should -Match 'shows nothing'
    }
}

Describe 'Alerts of Defender' {
    It 'finds an open alert older than the history period' {
        $replies = @((New-Reply "*'new'*" (New-RawAlert 'old' @{ createdDateTime = '2025-01-01T00:00:00Z' })), (New-Reply '*' @()))
        (Read-Test Defender $replies).Data.Id | Should -Be 'old'
    }
    It 'an unknown status is open, and only "resolved" is closed' {
        $result = Read-Test Defender (New-Reply '*' @((New-RawAlert 'a' @{ status = 'unknownFutureValue' }), (New-RawAlert 'b' @{ status = 'resolved' })))
        ($result.Data | Where-Object Id -EQ 'a').Open | Select-Object -First 1 | Should -BeTrue
        ($result.Data | Where-Object Id -EQ 'b').Open | Select-Object -First 1 | Should -BeFalse
    }
    It 'keeps an alert with missing fields' {
        $result = Read-Test Defender (New-Reply '*' @{ id = 'x' })
        $result.Status | Should -Be 'Done'
        $result.Data[0].Severity | Should -Be 'Unknown'
        $result.Data[0].Open | Should -BeTrue
    }
    It 'says so when some evidence cannot be read, and loses no alert' {
        $result = Read-Test Defender (New-Reply '*' @((New-RawAlert 'a' @{ evidence = @(@{ hostName = 'pc' }) }), (New-RawAlert 'b')))
        $result.Status | Should -Be 'Failed'
        $result.Data.Id | Sort-Object -Unique | Should -Be 'a', 'b'
    }
    It 'reads the users, devices and addresses of real answers' {
        $evidence = @(
            @{ '@odata.type' = '#microsoft.graph.security.userEvidence'; userAccount = @{ azureAdUserId = Get-Id 1; userPrincipalName = 'a@example.com' } }
            @{ '@odata.type' = '#microsoft.graph.security.deviceEvidence'; azureAdDeviceId = Get-Id 2; deviceDnsName = 'pc.example.com' }
            @{ '@odata.type' = '#microsoft.graph.security.ipEvidence'; ipAddress = '203.0.113.1'; countryLetterCode = 'CA' }
        )
        (Read-Test Defender (New-Reply '*' (New-RawAlert 'a' @{ evidence = $evidence }))).Data[0].Entities.Type | Should -Be 'User', 'Device', 'Address'
    }
    It 'keeps what was read before a failure' {
        $replies = @((New-Reply "*'new'*" (New-RawAlert 'a')), (New-Reply '*' @() 500))
        $result = Read-Test Defender $replies
        $result.Status | Should -Be 'Failed'
        $result.Data.Id | Should -Be 'a'
    }
    It 'finds the product by its name when Graph does not give its code' {
        $raw = New-RawAlert 'a' @{ serviceSource = 'unknownFutureValue'; productName = 'Microsoft Sentinel' }
        (Read-Test Defender (New-Reply '*' $raw)).Data[0].Product | Should -Be 'microsoftSentinel'
    }
    It 'refuses the link <_>' -ForEach 'https://evil.example/x', 'javascript:alert(1)', 'https://security.microsoft.com.evil.example/', 'https://security.microsoft.com/a)[x](https://evil.example' {
        (Read-Test Defender (New-Reply '*' (New-RawAlert 'a' @{ alertWebUrl = $_ }))).Data[0].Link | Should -Be 'https://security.microsoft.com/alerts'
    }
}

Describe 'Incidents of Sentinel' {
    It 'uses the number only for a copy of a Defender incident' {
        $list = foreach ($name in 'Microsoft XDR', 'Azure Sentinel') { @{ name = $name; properties = @{ title = 'T'; severity = 'High'; status = 'New'; createdTimeUtc = '2027-01-12T10:00:00Z'; providerName = $name; providerIncidentId = '3177' } } }
        $data = (Read-Test Sentinel (New-Reply '*' $list)).Data
        ($data | Where-Object Id -EQ 'Microsoft XDR')[0].IncidentNumber | Should -Be '3177'
        ($data | Where-Object Id -EQ 'Azure Sentinel')[0].IncidentNumber | Should -BeNullOrEmpty
    }
}

Describe 'Context' {
    It 'finds the administrators inside a group' {
        $replies = @(
            New-Reply '*roleAssignments*' @{ principalId = Get-Id 90; principal = @{ '@odata.type' = '#microsoft.graph.group' } }
            New-Reply "*groups/$(Get-Id 90)/transitiveMembers" @{ id = Get-Id 1 }
        )
        (Read-Test Roles $replies).Data | Should -Contain (Get-Id 1)
    }
    It 'stops if it cannot tell a group from a user' {
        (Read-Test Roles (New-Reply '*' @{ principalId = Get-Id 90; principal = @{} })).Status | Should -Be 'Failed'
    }
    It 'finds the consent that a user gave, and ignores what an administrator did to others' {
        $replies = @(
            New-Reply '*targetResources*' @()
            New-Reply '*initiatedBy*' @(
                @{ activityDisplayName = 'Consent to application'; activityDateTime = '2027-01-12T01:00:00Z'; result = 'success' }
                @{ activityDisplayName = 'Reset user password'; activityDateTime = '2027-01-12T01:00:00Z'; result = 'success' }
            )
        )
        (Read-Test Changes $replies (Get-Id 1)).Data[0].Entries.Kind | Should -Be 'Consent'
    }
    It 'recognises the change "<Name>" as <Kind>' -ForEach @(
        @{ Name = 'User registered security info'; Kind = 'SignInMethod' }
        @{ Name = 'Reset password (self-service)'; Kind = 'Password' }
        @{ Name = 'Add member to role completed (PIM activation)'; Kind = 'Role' }
        @{ Name = 'Add member to role requested (PIM activation)'; Kind = $null }
        @{ Name = 'Update user'; Kind = $null }
    ) {
        $replies = @((New-Reply '*targetResources*' @{ activityDisplayName = $Name; activityDateTime = '2027-01-12T01:00:00Z'; result = 'success' }), (New-Reply '*' @()))
        @((Read-Test Changes $replies (Get-Id 1)).Data[0].Entries | ForEach-Object Kind) -join '' | Should -Be "$Kind"
    }
    It 'reads the users of the most severe alerts first, and only real numbers' {
        $context = New-AlertContext
        $odd = [pscustomobject]@{ '@odata.type' = '#x.userEvidence'; userAccount = [pscustomobject]@{ azureAdUserId = "x' or 1 eq 1"; userPrincipalName = 'odd@example.com' } }
        $alerts = @(New-TestAlert $context @(New-User 1) -Severity low; New-TestAlert $context @(New-User 2) -Severity high; New-TestAlert $context @($odd))
        $entities = Resolve-AlertEntity -Alerts $alerts
        Get-UserToVerify -Alerts $alerts -Entities $entities | Should -Be (Get-Id 2), (Get-Id 1)
    }
}
