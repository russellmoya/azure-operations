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
    It '<Demo>: the run fails only if something is critical' -ForEach ($examples | Where-Object Language -EQ 'en') {
        (Invoke-Start @{ Demo = $Demo; FailOnCritical = $true }).Code | Should -Be ([int]$Critical)
        (Invoke-Start @{ Demo = $Demo }).Code | Should -Be 0
    }
    It 'can compare with its own state: nothing new, nothing solved' {
        $first = Invoke-Start @{ Demo = 'Problems' }
        $second = Invoke-Start @{ Demo = 'Problems'; PreviousState = $first.State }
        $second.Report | Should -Match ': 0 new, 9 still open, 0 solved'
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
        $run.Log | Should -Match '##vso\[task\.logissue type=error\]9 items need attention'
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
