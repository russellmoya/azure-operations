BeforeDiscovery {
    $examples = foreach ($language in 'en', 'fr') {
        @{ Demo = 'AllFine'; Folder = 'all-fine'; Language = $language; Critical = $false }
        @{ Demo = 'Savings'; Folder = 'savings'; Language = $language; Critical = $false }
        @{ Demo = 'CheckCannotRun'; Folder = 'check-cannot-run'; Language = $language; Critical = $true }
    }
}

BeforeAll {
    Import-Module "$PSScriptRoot/../../shared/Shared.psd1"
    Import-Module "$PSScriptRoot/../functions/Costs.psd1"
    $start = "$PSScriptRoot/../Start-CostReview.ps1"
    $demoSettings = "$PSScriptRoot/../demo/settings.psd1"
    $saved = $env:TF_BUILD
    $env:TF_BUILD = $null

    function Invoke-Start($Options) {
        $global:LASTEXITCODE = 0
        $log = & $start -OutputFolder "$TestDrive/out" @Options 6>&1 | Out-String
        [pscustomobject]@{
            Log    = $log
            Code   = $LASTEXITCODE
            Report = Get-Content "$TestDrive/out/costs-and-licences.md" -Raw
            State  = "$TestDrive/out/state.json"
        }
    }
    function Get-SampleAnswer($Folder) {
        # The sample answers, ready to be sent by the real network function.
        $files = foreach ($name in "$Folder/example.json", 'common.json') { Get-Content "$PSScriptRoot/../demo/$name" -Raw | ConvertFrom-Json }
        # The dates of the sample are fixed, so the answers are the same on any day.
        New-DemoReply -Samples $files -Now (Get-Date).ToUniversalTime()
    }
}
AfterAll { $env:TF_BUILD = $saved }

Describe 'Demo' {
    BeforeAll {
        Mock -ModuleName Shared Invoke-WebRequest { throw 'The demo used the network.' }
        InModuleScope Shared { function script:az { throw 'The demo used the Azure CLI.' } }
    }
    AfterAll { InModuleScope Shared { Remove-Item function:az } }

    It '<Demo> in <Language> gives the expected report, without the network' -ForEach $examples {
        $run = Invoke-Start @{ Demo = $Demo; Language = $Language }
        $expected = Get-Content "$PSScriptRoot/../demo/$Folder/expected.$Language.md" -Raw
        $run.Report.Replace("`r", '') | Should -Be $expected.Replace("`r", '')
        Should -Invoke -ModuleName Shared Invoke-WebRequest -Times 0 -Exactly
    }
    It '<Demo>: the run fails only if something is critical' -ForEach ($examples | Where-Object Language -EQ 'en') {
        (Invoke-Start @{ Demo = $Demo; FailOnCritical = $true }).Code | Should -Be ([int]$Critical)
        (Invoke-Start @{ Demo = $Demo }).Code | Should -Be 0
    }
    It 'gives for each recommendation: saving, risk, effort, proof, state, steps by hand and a link' {
        $report = (Invoke-Start @{ Demo = 'Savings' }).Report
        $items = $report -split '(?m)^### (?=\d+\. )' | Select-Object -Skip 1
        $items | Should -HaveCount 9
        foreach ($item in $items) {
            foreach ($field in '(Saving per month|Possible saving per month, not in the total): \S', 'Risk: (low|medium|high)\. \S', 'Effort: (low|medium|high)', 'Proof: \S', 'State: \S', 'By hand: \S', '\[Open\]\(https://\S+\)') {
                $item | Should -Match "(?m)^- $field"
            }
            $item | Should -Match '(?m)^  1\. \S'
        }
    }
    It 'gives decision lines that the script can read again' {
        $report = (Invoke-Start @{ Demo = 'Savings' }).Report
        $lines = [regex]::Matches($report, '(?m)^@\{ Id = .*\}$').Value
        $lines.Count | Should -BeGreaterThan 5
        Set-Content "$TestDrive/follow-up.psd1" "@{ Decisions = @(`n$($lines -join "`n")`n) }"
        $second = Invoke-Start @{ Demo = 'Savings'; FollowUpPath = "$TestDrive/follow-up.psd1" }
        $second.Report | Should -Match '(?m)^- State: accepted on 2027-01-18'
        # This increase was accepted as the new normal.
        $second.Report | Should -Not -Match 'Unusual increase'
    }
    It 'can compare with its own state: nothing new, nothing gone' {
        $first = Invoke-Start @{ Demo = 'Savings' }
        (Invoke-Start @{ Demo = 'Savings'; PreviousState = $first.State }).Report | Should -Match ': 0 new, [1-9]\d* still open, 0 no longer found'
    }
    It 'works without a previous report' {
        (Invoke-Start @{ Demo = 'AllFine'; PreviousState = "$TestDrive/none.json" }).Report | Should -Match 'No previous report'
    }
    It 'says so when a check is off' {
        Set-Content "$TestDrive/settings.psd1" (Get-Content $demoSettings -Raw).Replace("'InactiveAccounts'; Enabled = `$true", "'InactiveAccounts'; Enabled = `$false")
        (Invoke-Start @{ Demo = 'Savings'; SettingsPath = "$TestDrive/settings.psd1" }).Report | Should -Match 'Checks turned off in the settings: Accounts without a recent sign-in\.'
    }
    It 'shows the report on the run page of Azure DevOps, and only the conclusion in the errors' {
        $env:TF_BUILD = 'True'
        try { $run = Invoke-Start @{ Demo = 'CheckCannotRun' } } finally { $env:TF_BUILD = $null }
        $run.Log | Should -Match '##vso\[task\.uploadsummary\].*costs-and-licences\.md'
        $run.Log | Should -Match '##vso\[task\.setvariable variable=ReportWritten\]true'
        $run.Log | Should -Match '##vso\[task\.logissue type=error\]Problems: 1\.'
    }
}

Describe 'A real run where nothing works' {
    BeforeAll {
        Mock -ModuleName Shared Invoke-WebRequest { throw [System.Net.Http.HttpRequestException]::new('jane.doe@example.com') }
        Mock -ModuleName Shared Start-Sleep {}
        InModuleScope Shared { function script:az { $global:LASTEXITCODE = 1; 'jane.doe@example.com' } }
        $run = Invoke-Start @{ SettingsPath = $demoSettings; FailOnCritical = $true }
    }
    AfterAll { InModuleScope Shared { Remove-Item function:az } }

    It 'is never green: every check is critical and the run fails' {
        $run.Code | Should -Be 1
        $run.Report | Should -Not -Match 'Everything is fine|\| Fine \|'
        foreach ($name in 'Azure costs', 'App Service plans', 'Unattached disks and IP addresses', 'Project tags', 'Microsoft 365 licences', 'Accounts without a recent sign-in') {
            $run.Report | Should -Match "### Check not completed: $name"
        }
    }
    It 'shows no error message from outside' {
        $run.Log + $run.Report + (Get-Content $run.State -Raw) | Should -Not -Match 'jane'
    }
}

Describe 'A real run where everything answers' {
    BeforeAll {
        $script:sampleAnswers = @(Get-SampleAnswer savings)
        $script:sentRequests = [System.Collections.Generic.List[object]]::new()
        Mock -ModuleName Shared Start-Sleep {}
        Mock -ModuleName Shared Invoke-WebRequest {
            $given = $PesterBoundParameters['Token']
            $sentRequests.Add([pscustomobject]@{ Method = "$Method"; Used = "$($Uri.Host) <- $(if ($given) { [System.Net.NetworkCredential]::new('', $given).Password })" })
            foreach ($entry in $sampleAnswers) {
                if ($Uri.AbsoluteUri -like $entry.url) {
                    $body = $entry.replies[0].body
                    return [pscustomobject]@{ StatusCode = 200; Content = if ($body -is [string]) { $body } else { ConvertTo-Json $body -Depth 20 }; Headers = @{} }
                }
            }
            throw "No answer for $Uri"
        }
        InModuleScope Shared { function script:az { $global:LASTEXITCODE = 0; "for $($args[3])" } }
        $run = Invoke-Start @{ SettingsPath = $demoSettings }
        $all = $run.Log + $run.Report + (Get-Content $run.State -Raw)

        # The same answers, before a person has completed the settings.
        $text = (Get-Content $demoSettings -Raw).Replace("'00000000-0000-0000-0000-000000000000'", "''").Replace("'cccccccc-0000-0000-0000-000000000001'", "''")
        $text = $text.Replace('= 1500', '= 0').Replace('shop = 850; booking = 120; files = 210', '') -replace '(?m)^.*(Size|Sku) = .*$', ''
        Set-Content "$TestDrive/empty.psd1" $text
        $empty = Invoke-Start @{ SettingsPath = "$TestDrive/empty.psd1"; PreviousState = "$TestDrive/none.json"; FailOnCritical = $true }
    }
    AfterAll { InModuleScope Shared { Remove-Item function:az } }

    It 'runs every check completely' {
        $run.Report | Should -Not -Match 'Check not completed'
        [regex]::Matches($run.Log, '(?m)^Check \w+: Done').Count | Should -Be 6
    }
    It 'sends only GET, and gives each service its own token' {
        $sentRequests.Method | Sort-Object -Unique | Should -Be 'Get'
        $sentRequests.Used | Sort-Object -Unique | Should -Be 'graph.microsoft.com <- for https://graph.microsoft.com', 'management.azure.com <- for https://management.azure.com/'
    }
    It 'prints no token' { $all | Should -Not -Match 'for https' }
    It 'before the settings are complete, names the missing value, is not green and invents no amount' {
        $empty.Code | Should -Be 1
        [regex]::Matches($empty.Report, 'A value is missing in the settings \(SubscriptionId\)').Count | Should -Be 4
        $empty.Report | Should -Match 'not known: no price in the settings for SPE_E3'
        $empty.Report | Should -Not -Match '\d CAD'
    }
    It 'asks Microsoft 365 for no name and no address, and never writes the identifier of an account' {
        $code = Get-ChildItem "$PSScriptRoot/../checks", "$PSScriptRoot/../functions" -Filter *.ps1 | Get-Content -Raw
        ($code -join "`n") | Should -Not -Match 'displayName|userPrincipalName|\bmail\b|givenName'
        $all | Should -Not -Match 'bbbbbbbb-'
    }
}

Describe 'Personal data and secrets' {
    BeforeAll {
        . "$PSScriptRoot/helpers/New-CostTestContext.ps1"
        function Add-Trap($Node) {
            # Adds an address to every name that the report shows, and personal or secret fields everywhere.
            if ($Node -is [array]) { foreach ($entry in $Node) { Add-Trap $entry }; return }
            if ($Node -isnot [pscustomobject]) { return }
            foreach ($property in @($Node.PSObject.Properties)) {
                if ($property.Name -eq 'name' -and $property.Value -is [string] -and $property.Value -match '-old$') { $property.Value += ' jane.trap@example.com' }
                else { Add-Trap $property.Value }
            }
            foreach ($name in 'displayName', 'userPrincipalName', 'mail', 'createdBy', 'secretText') { $Node | Add-Member -NotePropertyName $name -NotePropertyValue 'TRAP Jane' -Force }
        }
        # A project tag can hold an address too. This one also increases, so its Id is written in the report.
        $trap = @{ id = '/subscriptions/0/resourceGroups/rg-demo-old/providers/a/b/jane.trap@example.com'; service = 'Test'; perDay = 100; from = '2027-01-12'; tags = @{ project = 'jane.trap@example.com' } }
        $context = New-CostTestContext -Costs $trap
        $context.DemoReplies = @(
            foreach ($entry in Get-Content "$PSScriptRoot/../demo/savings/example.json", "$PSScriptRoot/../demo/common.json" -Raw | ConvertFrom-Json | ForEach-Object replies) {
                foreach ($reply in $entry.replies) { Add-Trap $reply.body }
                $entry
            }
            $context.DemoReplies
        )
        $output = foreach ($check in $context.Settings.Checks) {
            Invoke-Check -Context $context -Name $check.Name -Path "$PSScriptRoot/../checks/$($check.Name).ps1" 6>&1
        }
        $results = @($output | Where-Object { $_ -isnot [System.Management.Automation.InformationRecord] })
        $comparison = Compare-Report -Context $context -Results $results
        $all = ($output | Where-Object { $_ -is [System.Management.Automation.InformationRecord] } | Out-String) +
        (ConvertTo-CostReport -Context $context -Results $results -Comparison $comparison) + (Get-ReportState -Context $context -Results $results -Comparison $comparison | ConvertTo-Json -Depth 5)
    }
    It 'the test is real: the traps were in texts that the report shows' {
        $results.Status | Should -Not -Contain 'Failed'
        ([regex]::Matches($all, '\(hidden\)')).Count | Should -BeGreaterThan 5
        $all | Should -Match 'Unusual increase: \(hidden\), Test'
    }
    It 'the lines to copy are still accepted, and stay the same from one report to the next' {
        $lines = [regex]::Matches($all, '(?m)^@\{ Id = .*\}$').Value
        $lines | Should -Not -BeNullOrEmpty
        Set-Content "$TestDrive/follow-up.psd1" "@{ Decisions = @(`n$($lines -join "`n")`n) }"
        (Import-FollowUp -Path "$TestDrive/follow-up.psd1").Id | Where-Object { $_ -notin $results.Items.Id } | Should -BeNullOrEmpty
        Get-SafeId 'disk:rg/a jane@example.com' | Should -Be (Get-SafeId 'disk:RG/A Jane@example.com')
        Get-SafeId 'disk:rg/a jane@example.com' | Should -Not -Be (Get-SafeId 'disk:rg/a john@example.com')
    }
    It '"<_>" never reaches the report, the state or the log' -ForEach 'jane', 'TRAP', 'example\.com', 'bbbbbbbb-' { $all | Should -Not -Match $_ }
}
