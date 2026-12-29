BeforeDiscovery {
    $examples = foreach ($language in 'en', 'fr') {
        @{ Demo = 'AllFine'; Folder = 'all-fine'; Language = $language; Critical = $false }
        @{ Demo = 'Problems'; Folder = 'problems'; Language = $language; Critical = $true }
        @{ Demo = 'CheckCannotRun'; Folder = 'check-cannot-run'; Language = $language; Critical = $true }
    }
}

BeforeAll {
    Import-Module "$PSScriptRoot/../../shared/Shared.psd1"
    $start = "$PSScriptRoot/../Start-DailyHealth.ps1"
    $saved = $env:TF_BUILD, $env:SYSTEM_ACCESSTOKEN, $env:SYSTEM_DEFINITIONID
    $env:TF_BUILD = $env:SYSTEM_ACCESSTOKEN = $env:SYSTEM_DEFINITIONID = $null

    function Invoke-Start($Options) {
        $global:LASTEXITCODE = 0
        $log = & $start -OutputFolder "$TestDrive/out" @Options 6>&1 | Out-String
        [pscustomobject]@{
            Log    = $log
            Code   = $LASTEXITCODE
            Report = Get-Content "$TestDrive/out/daily-health.md" -Raw
            State  = "$TestDrive/out/state.json"
        }
    }
}
AfterAll { $env:TF_BUILD, $env:SYSTEM_ACCESSTOKEN, $env:SYSTEM_DEFINITIONID = $saved }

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
    It '<Demo>: each item says since when, the impact, the action, and has a link' -ForEach ($examples | Where-Object Language -EQ 'en') {
        $report = (Invoke-Start @{ Demo = $Demo }).Report
        foreach ($item in ($report -split '(?m)^### ' | Select-Object -Skip 1)) {
            $item | Should -Match '(?m)^- (Since|Planned for): \S'
            $item | Should -Match '(?m)^- Impact: \S'
            $item | Should -Match '(?m)^- Suggested action: \S'
            $item | Should -Match '(?m)^- \[Open\]\(https://\S+\)'
        }
    }
    It '<Demo>: the run fails only if something is critical' -ForEach ($examples | Where-Object Language -EQ 'en') {
        (Invoke-Start @{ Demo = $Demo; FailOnCritical = $true }).Code | Should -Be ([int]$Critical)
        (Invoke-Start @{ Demo = $Demo }).Code | Should -Be 0
    }
    It 'can compare with its own state: nothing new, nothing solved' {
        $first = Invoke-Start @{ Demo = 'Problems' }
        $second = Invoke-Start @{ Demo = 'Problems'; PreviousState = $first.State }
        $second.Report | Should -Match ': 0 new, [1-9]\d* still open, 0 solved'
    }
    It 'says so when a check is off, and does not call its open item solved' {
        $settings = (Get-Content "$PSScriptRoot/../demo/settings.psd1" -Raw).Replace("'Backups'; Enabled = `$true", "'Backups'; Enabled = `$false")
        Set-Content "$TestDrive/settings.psd1" $settings
        $run = Invoke-Start @{ Demo = 'Problems'; SettingsPath = "$TestDrive/settings.psd1" }
        $run.Report | Should -Match 'Checks turned off in the settings: Backups\.'
        $run.Report | Should -Match '(?s)## Not verified this time \(1\)\s+- Backup failed: vm-demo-files'
    }
    It 'works without a previous report' {
        (Invoke-Start @{ Demo = 'AllFine'; PreviousState = "$TestDrive/none.json" }).Report | Should -Match 'No previous report'
    }
    It 'shows the report on the run page of Azure DevOps, and only the conclusion in the errors' {
        $env:TF_BUILD = 'True'
        try { $run = Invoke-Start @{ Demo = 'Problems' } } finally { $env:TF_BUILD = $null }
        $run.Log | Should -Match '##vso\[task\.uploadsummary\].*daily-health\.md'
        $run.Log | Should -Match '##vso\[task\.logissue type=error\]\d+ items need attention'
    }
}

Describe 'A real run where nothing works' {
    BeforeAll {
        Mock -ModuleName Shared Invoke-WebRequest { throw [System.Net.Http.HttpRequestException]::new('jane.doe@example.com') }
        Mock -ModuleName Shared Start-Sleep {}
        InModuleScope Shared { function script:az { $global:LASTEXITCODE = 1; 'jane.doe@example.com' } }
        $settings = (Get-Content "$PSScriptRoot/../settings.psd1" -Raw).Replace('00000000-0000-0000-0000-000000000000', '11111111-0000-0000-0000-000000000000')
        Set-Content "$TestDrive/settings.psd1" $settings
        $run = Invoke-Start @{ SettingsPath = "$TestDrive/settings.psd1"; FailOnCritical = $true }
    }
    AfterAll { InModuleScope Shared { Remove-Item function:az } }

    It 'is never green: every check is critical and the run fails' {
        $run.Code | Should -Be 1
        $run.Report | Should -Not -Match 'Everything is fine|\| Fine \|'
        foreach ($name in 'Resource health', 'Azure Monitor alerts', 'Azure service health', 'Backups', 'Key Vault expiry dates', 'Entra app credentials', 'Azure DevOps pipelines', 'Microsoft 365 health') {
            $run.Report | Should -Match "### Check not completed: $name"
        }
        $run.Report | Should -Match '### Example site does not answer'
    }
    It 'shows no error message from outside' {
        $run.Log + $run.Report + (Get-Content $run.State -Raw) | Should -Not -Match 'jane'
    }
}

Describe 'A real run where everything answers' {
    BeforeAll {
        # The sample answers come through the real network function this time.
        $script:sampleAnswers = (Get-Content "$PSScriptRoot/../demo/common.json" -Raw | ConvertFrom-Json).replies
        $script:sentRequests = [System.Collections.Generic.List[object]]::new()
        Mock -ModuleName Shared Start-Sleep {}
        Mock -ModuleName Shared Invoke-WebRequest {
            $given = $PesterBoundParameters['Token']
            $sentRequests.Add([pscustomobject]@{ Host = $Uri.Host; Method = "$Method"; Token = if ($given) { [System.Net.NetworkCredential]::new('', $given).Password } })
            foreach ($entry in $sampleAnswers) {
                if ($Uri.AbsoluteUri -like $entry.url) {
                    $body = $entry.replies[0].PSObject.Properties['body']
                    return [pscustomobject]@{ StatusCode = 200; Content = if ($body) { ConvertTo-Json $body.Value -Depth 20 } else { 'ok' }; Headers = @{} }
                }
            }
            throw "No answer for $Uri"
        }
        InModuleScope Shared { function script:az { $global:LASTEXITCODE = 0; "for $($args[3])" } }
        $settings = (Get-Content "$PSScriptRoot/../demo/settings.psd1" -Raw).Replace('00000000-0000-0000-0000-000000000000', '11111111-0000-0000-0000-000000000000')
        Set-Content "$TestDrive/settings.psd1" $settings
        $env:SYSTEM_ACCESSTOKEN = 'for this job'
        try { $run = Invoke-Start @{ SettingsPath = "$TestDrive/settings.psd1" } } finally { $env:SYSTEM_ACCESSTOKEN = $null }
    }
    AfterAll { InModuleScope Shared { Remove-Item function:az } }

    It 'runs every check completely' {
        $run.Report | Should -Not -Match 'Check not completed'
        $count = @(Get-ChildItem "$PSScriptRoot/../checks/*.ps1").Count
        [regex]::Matches($run.Log, '(?m)^Check \w+: Done').Count | Should -Be $count
    }
    It 'sends only GET, and gives each service its own token' {
        $sentRequests.Method | Sort-Object -Unique | Should -Be 'Get'
        $used = $sentRequests | ForEach-Object { "$($_.Host) <- $($_.Token)" } | Sort-Object -Unique
        $used | Should -Be @(
            'booking.example.com <- '
            'dev.azure.com <- for this job'
            'graph.microsoft.com <- for https://graph.microsoft.com'
            'kv-demo-web.vault.azure.net <- for https://vault.azure.net'
            'management.azure.com <- for https://management.azure.com/'
            'shop.example.com <- '
        )
    }
    It 'prints no token' { $run.Log + $run.Report + (Get-Content $run.State -Raw) | Should -Not -Match 'for this job|for https' }
}

Describe 'A real run where only one check is on' {
    BeforeAll {
        Mock -ModuleName Shared Start-Sleep {}
        Mock -ModuleName Shared Invoke-WebRequest { [pscustomobject]@{ StatusCode = 200; Content = 'ok'; Headers = @{} } }
        InModuleScope Shared { function script:az { $global:LASTEXITCODE = 1 } }
        $settings = (Get-Content "$PSScriptRoot/../settings.psd1" -Raw).Replace('00000000-0000-0000-0000-000000000000', '11111111-0000-0000-0000-000000000000')
        $settings = $settings.Replace('Enabled = $true', 'Enabled = $false').Replace("'AppAddresses'; Enabled = `$false", "'AppAddresses'; Enabled = `$true")
        Set-Content "$TestDrive/settings.psd1" $settings
        $run = Invoke-Start @{ SettingsPath = "$TestDrive/settings.psd1"; FailOnCritical = $true }
    }
    AfterAll { InModuleScope Shared { Remove-Item function:az } }

    It 'does not fail because of a sign-in that no check needs' {
        $run.Code | Should -Be 0
        $run.Report | Should -Match '^\*\*Everything is fine\*\*'
        $run.Report | Should -Match 'Checks turned off in the settings: Resource health, Azure Monitor alerts'
    }
    It 'sends no token to an app address' {
        Should -Invoke -ModuleName Shared Invoke-WebRequest -Times 1 -Exactly -Scope Describe
        Should -Invoke -ModuleName Shared Invoke-WebRequest -Times 0 -Exactly -Scope Describe -ParameterFilter { $PesterBoundParameters.ContainsKey('Token') }
    }
}

Describe 'Personal data and secrets' {
    BeforeAll {
        . "$PSScriptRoot/../../shared/tests/helpers/New-TestContext.ps1"

        function Add-Trap($Node) {
            # Adds personal and secret fields everywhere, and an address inside the texts that are shown.
            if ($Node -is [array]) { foreach ($entry in $Node) { Add-Trap $entry }; return }
            if ($Node -isnot [pscustomobject]) { return }
            foreach ($property in @($Node.PSObject.Properties)) {
                if ($property.Name -in 'title', 'displayName', 'entityFriendlyName' -and $property.Value) { $property.Value += ' jane.trap@example.com' }
                elseif ($property.Name -eq 'definition') { $property.Value.name += ' jane.trap@example.com' }
                else { Add-Trap $property.Value }
            }
            $traps = @{
                requestedFor = @{ displayName = 'Jane Trap'; uniqueName = 'jane.trap@example.com' }
                createdBy = 'Jane Trap'; lastModifiedUserName = 'jane.trap@example.com'; owners = @('Jane Trap')
                hint = 'Tr4'; secretText = 'TRAPSECRET'; key = 'TRAPKEY'; secretValue = 'TRAPVALUE'; description = 'Call Jane Trap'
            }
            foreach ($name in $traps.Keys) { $Node | Add-Member -NotePropertyName $name -NotePropertyValue $traps[$name] -Force }
        }

        $demo = "$PSScriptRoot/../demo"
        $replies = @((Get-Content "$demo/problems/example.json" -Raw | ConvertFrom-Json).replies) + @((Get-Content "$demo/common.json" -Raw | ConvertFrom-Json).replies)
        foreach ($entry in $replies) { foreach ($reply in $entry.replies) { if ($reply.PSObject.Properties['body']) { Add-Trap $reply.body } } }

        $context = New-TestContext -Settings (Import-PowerShellDataFile "$demo/settings.psd1")
        $context.DemoReplies = $replies
        $output = foreach ($check in $context.Settings.Checks) {
            Invoke-Check -Context $context -Name $check.Name -Path "$PSScriptRoot/../checks/$($check.Name).ps1" 6>&1
        }
        $log = $output | Where-Object { $_ -is [System.Management.Automation.InformationRecord] } | Out-String
        $results = @($output | Where-Object { $_ -isnot [System.Management.Automation.InformationRecord] })
        $comparison = Compare-Report -Context $context -Results $results
        $all = $log + (ConvertTo-MarkdownReport -Context $context -Results $results -Comparison $comparison) + ($comparison.State | ConvertTo-Json -Depth 5)
    }
    It 'the test is real: the traps were in texts that the report shows' {
        $results.Status | Should -Not -Contain 'Failed'
        ([regex]::Matches($all, '\(hidden\)')).Count | Should -BeGreaterThan 5
    }
    It '"<_>" never reaches the report, the state or the log' -ForEach 'jane', 'Tr4', 'TRAPSECRET', 'TRAPKEY', 'TRAPVALUE' {
        $all | Should -Not -Match $_
    }
}
