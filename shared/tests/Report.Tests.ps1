BeforeAll {
    Import-Module "$PSScriptRoot/../Shared.psd1"
    . "$PSScriptRoot/helpers/New-TestContext.ps1"

    function New-TestResult($Name, $Items = @(), $Status = 'Done') {
        [pscustomobject]@{ Name = $Name; Status = $Status; Items = @($Items) }
    }
    function New-TestItem($Context, $Id, $Level = 'Critical', $Check = 'Backups') {
        New-ReportItem -Context $Context -Check $Check -Level $Level -Id $Id -Text 'Backup.Failed' -Values 'vm-1', 'vault-1'
    }
}

Describe 'Protect-Text' {
    It 'hides <Case>' -ForEach @(
        @{ Case = 'an email address'; Text = 'by jane.doe@example.com today'; Secret = 'jane' }
        @{ Case = 'a guest account'; Text = 'jane_x.com#EXT#@tenant.onmicrosoft.com'; Secret = 'jane' }
        @{ Case = 'a signature'; Text = 'https://x/y?sig=abc123&b=1'; Secret = 'abc123' }
        @{ Case = 'a token'; Text = ('ey' + 'JhbGciOiJIUzI1NiJ9.abc.def'); Secret = 'abc' }
    ) {
        InModuleScope Shared -Parameters @{ t = $Text } { Protect-Text $t } | Should -Not -Match $Secret
    }
    It 'neutralises Markdown and HTML' {
        InModuleScope Shared { Protect-Text "a`n# b [x](y) <script> | c" } | Should -Be 'a \# b \[x\](y) &lt;script&gt; \| c'
    }
    It 'keeps normal resource names' {
        InModuleScope Shared { Protect-Text 'rg-shop_prod.v2' } | Should -Be 'rg-shop_prod.v2'
    }
}

Describe 'ConvertTo-UtcDate' {
    It 'reads <Value>' -ForEach @(
        @{ Value = '2027-01-12T05:10:00-05:00' }, @{ Value = '2027-01-12T10:10:00' }, @{ Value = 1799748600 }
        @{ Value = [datetime]::new(2027, 1, 12, 10, 10, 0, [System.DateTimeKind]::Unspecified) }
    ) {
        ConvertTo-UtcDate $Value | Should -Be ([datetime]::new(2027, 1, 12, 10, 10, 0, [System.DateTimeKind]::Utc))
    }
    It 'returns nothing for an empty value' { ConvertTo-UtcDate $null | Should -BeNullOrEmpty }
}

Describe 'Invoke-Check' {
    BeforeAll {
        $context = New-TestContext
        function Invoke-TestCheck($Code, $Enabled = $true) {
            Set-Content "$TestDrive/check.ps1" "param(`$Context)`n$Code"
            Invoke-Check -Context $context -Name Backups -Path "$TestDrive/check.ps1" -Enabled $Enabled 6>$null
        }
        $good = "New-ReportItem -Context `$Context -Check Backups -Level Attention -Id a -Text Backup.Failed -Values x, y"
    }
    It 'turns an unknown error into a critical item, without its message' {
        $result = Invoke-TestCheck 'throw "secret of jane"'
        $result.Status | Should -Be 'Failed'
        $result.Items.Level | Should -Be 'Critical'
        $result.Items | ConvertTo-Json | Should -Not -Match 'jane'
    }
    It 'keeps what was found before the error' {
        (Invoke-TestCheck "$good`nStop-Check -Reason Timeout").Items.Count | Should -Be 2
    }
    It 'gives a useful link when a check cannot run: <Reason> <Detail>' -ForEach @(
        @{ Reason = 'NothingConfigured'; Detail = 'SubscriptionId'; Link = 'https://portal.azure.com/#browse/resourcegroups' }
        @{ Reason = 'NothingConfigured'; Detail = 'AzureDevOps.Project'; Link = 'https://dev.azure.com/' }
        @{ Reason = 'SignIn'; Detail = 'AzureDevOps'; Link = 'https://status.dev.azure.com/' }
        @{ Reason = 'Timeout'; Detail = 'graph.microsoft.com'; Link = 'https://status.cloud.microsoft/' }
        @{ Reason = 'Timeout'; Detail = 'management.azure.com'; Link = 'https://azure.status.microsoft/' }
    ) {
        (Invoke-TestCheck "Stop-Check -Reason $Reason -Detail $Detail").Items[0].Link | Should -Be $Link
    }
    It 'fails when a check returns something else than an item' {
        (Invoke-TestCheck '"oops"').Status | Should -Be 'Failed'
    }
    It 'fails when a check reads a field that does not exist' {
        (Invoke-TestCheck '$x = [pscustomobject]@{ a = 1 }; $null = $x.b').Status | Should -Be 'Failed'
    }
    It 'is done when a check finds nothing' {
        $result = Invoke-TestCheck '# nothing to report'
        $result.Status | Should -Be 'Done'
        $result.Items.Count | Should -Be 0
    }
    It 'does not run a check that is off' {
        $result = Invoke-TestCheck 'throw "must not run"' $false
        $result.Status | Should -Be 'Off'
        $result.Items.Count | Should -Be 0
    }
}

Describe 'Compare-Report' {
    It 'marks an item as new or still open and keeps the first date' {
        $context = New-TestContext -PreviousState (New-PreviousState @{ id = 'a'; firstSeen = '2027-01-08T10:10:00Z' })
        $a = New-TestItem $context 'a'
        $b = New-TestItem $context 'b'
        $null = Compare-Report -Context $context -Results (New-TestResult Backups $a, $b)
        $a.Change, $b.Change | Should -Be 'Open', 'New'
        $a.FirstSeen | Should -Be ([datetime]::new(2027, 1, 8, 10, 10, 0, [System.DateTimeKind]::Utc))
    }
    It 'says solved only when the check ran: <Status>' -ForEach @(
        @{ Status = 'Done'; Solved = 1; Unknown = 0 }
        @{ Status = 'Failed'; Solved = 0; Unknown = 1 }
        @{ Status = 'Off'; Solved = 0; Unknown = 1 }
    ) {
        $context = New-TestContext -PreviousState (New-PreviousState @{ id = 'a' })
        $result = Compare-Report -Context $context -Results (New-TestResult Backups @() $Status)
        $result.Solved.Count, $result.Unknown.Count | Should -Be $Solved, $Unknown
        $result.State.items.Count | Should -Be $Unknown
    }
    It 'keeps a not verified item until its check runs again' {
        $context = New-TestContext -PreviousState (New-PreviousState @{ id = 'a'; firstSeen = '2027-01-08T10:10:00Z' })
        $state = (Compare-Report -Context $context -Results (New-TestResult Backups @() Failed)).State | ConvertTo-Json -Depth 5 | ConvertFrom-Json
        $context = New-TestContext -PreviousState $state
        (Compare-Report -Context $context -Results (New-TestResult Backups)).Solved.id | Should -Be 'a'
    }
    It 'never calls an information item new, open or solved, but keeps its first date' {
        $context = New-TestContext -PreviousState (New-PreviousState)
        $item = New-TestItem $context 'a' Information
        $state = (Compare-Report -Context $context -Results (New-TestResult Backups $item)).State | ConvertTo-Json -Depth 5 | ConvertFrom-Json
        $item.Change | Should -BeNullOrEmpty
        $state.items.firstSeen | Should -Be $context.Now

        $later = New-TestContext -PreviousState $state
        (Compare-Report -Context $later -Results (New-TestResult Backups)).Solved.Count | Should -Be 0
    }
    It 'calls an item new when it was only information before' {
        $context = New-TestContext -PreviousState (New-PreviousState @{ id = 'a'; level = 'Information' })
        $item = New-TestItem $context 'a' Critical
        $null = Compare-Report -Context $context -Results (New-TestResult Backups $item)
        $item.Change | Should -Be 'New'
    }
    It 'calls a failure solved when only information remains' {
        $context = New-TestContext -PreviousState (New-PreviousState @{ id = 'a' })
        (Compare-Report -Context $context -Results (New-TestResult Backups (New-TestItem $context 'a' Information))).Solved.id | Should -Be 'a'
    }
    It 'remembers when each check last ran completely' {
        $context = New-TestContext -PreviousState (New-PreviousState -Checks @{ Backups = '2027-01-08T10:10:00Z' })
        $checks = (Compare-Report -Context $context -Results (New-TestResult Backups @() Failed), (New-TestResult Pipelines), (New-TestResult AzureAlerts @() Off)).State.checks
        $checks.Backups | Should -Be '2027-01-08T10:10:00Z'
        $checks.Pipelines | Should -Be $context.Now
        $checks.Contains('AzureAlerts') | Should -BeFalse
    }
}

Describe 'Get-LookBack' {
    It 'goes back <Case>' -ForEach @(
        @{ Case = '24 hours without a previous report'; Previous = $null; Expected = '2027-01-11 10:10' }
        @{ Case = '24 hours after a manual run'; Previous = @{ Date = '2027-01-12T09:00:00Z' }; Expected = '2027-01-11 10:10' }
        @{ Case = 'over the weekend'; Previous = @{ Date = '2027-01-08T10:10:00Z' }; Expected = '2027-01-08 10:10' }
        @{ Case = 'to the start of an open item'; Previous = @{ Items = @(@{ id = 'a'; since = '2027-01-05T01:00:00Z' }) }; Expected = '2027-01-05 01:00' }
        @{ Case = '24 hours when another check has an open item'; Previous = @{ Items = @(@{ id = 'a'; check = 'Pipelines'; since = '2027-01-05T01:00:00Z' }) }; Expected = '2027-01-11 10:10' }
        @{ Case = 'to the last day when the check could run'; Previous = @{ Checks = @{ Backups = '2027-01-07T10:10:00Z' } }; Expected = '2027-01-07 10:10' }
        @{ Case = '24 hours when only information was found earlier'; Previous = @{ Items = @(@{ id = 'a'; level = 'Information'; since = '2027-01-05T01:00:00Z' }) }; Expected = '2027-01-11 10:10' }
        @{ Case = '30 days at most'; Previous = @{ Date = '2026-01-01T00:00:00Z' }; Expected = '2026-12-13 10:10' }
    ) {
        $state = if ($Previous) { New-PreviousState @Previous }
        (Get-LookBack -Context (New-TestContext -PreviousState $state) -Check Backups).ToString('yyyy-MM-dd HH:mm') | Should -Be $Expected
    }
}

Describe 'ConvertTo-MarkdownReport' {
    BeforeAll {
        function Get-TestReport($Context, $Results) {
            ConvertTo-MarkdownReport -Context $Context -Results $Results -Comparison (Compare-Report -Context $Context -Results $Results)
        }
    }
    It 'starts with "<Headline>" in <Language> for <Count> item(s)' -ForEach @(
        @{ Language = 'en'; Count = 0; Headline = 'Everything is fine' }
        @{ Language = 'en'; Count = 1; Headline = '1 item needs attention' }
        @{ Language = 'en'; Count = 3; Headline = '3 items need attention' }
        @{ Language = 'fr'; Count = 0; Headline = 'Tout va bien' }
        @{ Language = 'fr'; Count = 1; Headline = '1 point demande votre attention' }
        @{ Language = 'fr'; Count = 3; Headline = '3 points demandent votre attention' }
    ) {
        $context = New-TestContext -Language $Language
        $items = @(if ($Count) { 1..$Count | ForEach-Object { New-TestItem $context "i$_" } })
        ((Get-TestReport $context (New-TestResult Backups $items)) -split "`n")[0] | Should -Be "**$Headline**"
    }
    It 'shows critical, then attention, then information, and does not count information' {
        $context = New-TestContext
        $report = Get-TestReport $context (New-TestResult Backups (New-TestItem $context a Information), (New-TestItem $context b Attention), (New-TestItem $context c Critical))
        $report | Should -Match '(?s)## Critical.*## Attention.*## Information'
        $report | Should -Match '^\*\*2 items'
    }
    It 'says which checks are off' {
        Get-TestReport (New-TestContext) (New-TestResult Backups), (New-TestResult Pipelines @() Off) | Should -Match 'turned off.*Azure DevOps pipelines'
    }
}

Describe 'Import-PreviousState' {
    It 'returns nothing for <Case>' -ForEach @(
        @{ Case = 'a damaged file'; Content = '{ oops' }
        @{ Case = 'another version'; Content = '{ "version": 2, "date": "2027-01-01T00:00:00Z", "items": [] }' }
    ) {
        Set-Content "$TestDrive/state.json" $Content
        Import-PreviousState -Path "$TestDrive/state.json" 6>$null | Should -BeNullOrEmpty
    }
    It 'returns nothing without a file' { Import-PreviousState -Path "$TestDrive/none.json" | Should -BeNullOrEmpty }
}

Describe 'Write-ReportFile' {
    It 'refuses a name that leaves the folder' {
        { Write-ReportFile -Folder $TestDrive -Name '../x.md' -Content a } | Should -Throw
    }
}

Describe 'New-ReportItem' {
    It 'keeps no email address in the Id, and still tells two apart' {
        $context = New-TestContext
        $a = New-TestItem $context 'backup:jane@example.com'
        $b = New-TestItem $context 'backup:john@example.com'
        $a.Id | Should -Match '^backups:[0-9a-f]{12}$'
        $a.Id | Should -Not -Be $b.Id
        (New-TestItem $context 'backup:JANE@example.com').Id | Should -Be $a.Id
    }
    It 'accepts only a web link, and closes it safely' -ForEach @(
        @{ Link = 'javascript:alert(1)'; Expected = '' }
        @{ Link = 'https://example.com/a b(c)'; Expected = 'https://example.com/a%20b%28c%29' }
    ) {
        (New-ReportItem -Context (New-TestContext) -Check Backups -Level Critical -Id a -Text 'Backup.Failed' -Values a, b -Link $Link).Link | Should -Be $Expected
    }
}
