BeforeDiscovery {
    $examples = foreach ($language in 'en', 'fr') {
        @{ Demo = 'Problems'; Folder = 'problems'; Language = $language }
        @{ Demo = 'SourceCannotRun'; Folder = 'source-cannot-run'; Language = $language }
    }
}

BeforeAll {
    Import-Module "$PSScriptRoot/../../shared/Shared.psd1"
    $start = "$PSScriptRoot/../Start-SecurityAlerts.ps1"
    $saved = $env:TF_BUILD, $env:SYSTEM_ACCESSTOKEN
    $env:TF_BUILD = $env:SYSTEM_ACCESSTOKEN = $null

    function Invoke-Start($Options) {
        $global:LASTEXITCODE = 0
        $log = & $start -OutputFolder "$TestDrive/out" @Options 6>&1 | Out-String
        [pscustomobject]@{ Log = $log; Code = $LASTEXITCODE; Report = Get-Content "$TestDrive/out/security-alerts.md" -Raw; State = "$TestDrive/out/state.json" }
    }
}
AfterAll { $env:TF_BUILD, $env:SYSTEM_ACCESSTOKEN = $saved }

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
    It 'shows each of the 40 open alerts once, and exactly 3 urgent incidents' {
        $report = (Invoke-Start @{ Demo = 'Problems' }).Report
        $data = (Get-Content "$PSScriptRoot/../demo/common.json" -Raw | ConvertFrom-Json).replies.replies.body.value
        $defender = @($data | Where-Object { $_.PSObject.Properties['alertWebUrl'] -and $_.status -ne 'resolved' } | Sort-Object id -Unique | ForEach-Object alertWebUrl)
        $sentinel = @($data | Where-Object { $_.PSObject.Properties['properties'] -and $_.properties.status -ne 'Closed' } | ForEach-Object { $_.properties.incidentUrl })
        $links = $defender + $sentinel
        $links | Should -HaveCount 40
        foreach ($link in $links) { [regex]::Matches($report, "\($([regex]::Escape($link))\)").Count | Should -Be 1 -Because $link }
        $report | Should -Match 'Open alerts read: 40\.'
        $report | Should -Match '(?m)^## Urgent \(3\)'
    }
    It 'gives each incident a summary, a score with reasons, proof, checks, an action and both risks' {
        $incidents = (Invoke-Start @{ Demo = 'Problems' }).Report -split '(?m)^### ' | Select-Object -Skip 1
        $incidents.Count | Should -Be 13
        foreach ($incident in $incidents) {
            foreach ($part in 'Summary: \S', 'Score \d+: \w+', 'About: \S', 'Context: \S', 'Proof:\n  - 20\d\d', 'What to check: \S', 'Proposed action: \S', 'If we act and it was harmless: \S', 'If we do nothing and it was real: \S') { $incident | Should -Match "- $part" }
        }
    }
    It 'keeps a lowered incident in the list, with its reason' {
        $report = (Invoke-Start @{ Demo = 'Problems' }).Report
        $lowered = @($report -split '(?m)^### ' | Where-Object { $_ -match '\(-25\)' })
        $lowered | Should -HaveCount 3
        $lowered | ForEach-Object { $_ | Should -Match 'Why it was lowered: \S' }
    }
    It 'a source that fails makes the report "not complete", and nothing is lowered' {
        $run = Invoke-Start @{ Demo = 'SourceCannotRun'; FailOnCritical = $true }
        $run.Code | Should -Be 1
        $run.Report | Should -Match '^\*\*This report is not complete'
        $run.Report | Should -Not -Match '\(-25\)'
    }
    It 'fails only on request' {
        (Invoke-Start @{ Demo = 'Problems'; FailOnCritical = $true }).Code | Should -Be 1
        (Invoke-Start @{ Demo = 'Problems' }).Code | Should -Be 0
    }
    It 'nothing is new when it compares with its own state' {
        $first = Invoke-Start @{ Demo = 'Problems' }
        Copy-Item $first.State "$TestDrive/previous.json"
        (Invoke-Start @{ Demo = 'Problems'; PreviousState = "$TestDrive/previous.json" }).Report | Should -Match 'New or changed: 0\.'
    }
    It 'does not call an alert new after a source was missing for one run' {
        $failed = Invoke-Start @{ Demo = 'SourceCannotRun'; PreviousState = (Invoke-Start @{ Demo = 'Problems' }).State }
        Copy-Item $failed.State "$TestDrive/previous.json" -Force
        (Invoke-Start @{ Demo = 'Problems'; PreviousState = "$TestDrive/previous.json" }).Report | Should -Match 'New or changed: 0\.'
    }
    It 'says how many users were not read when there are too many, and lowers nothing for them' {
        Set-Content "$TestDrive/limit.psd1" (Get-Content "$PSScriptRoot/../demo/settings.psd1" -Raw).Replace('MaxUsers = 50', 'MaxUsers = 2')
        $report = (Invoke-Start @{ Demo = 'Problems'; SettingsPath = "$TestDrive/limit.psd1" }).Report
        $report | Should -Match 'because of the limit in the settings: 9\.'
        @($report -split '(?m)^### ' | Where-Object { $_ -match '\(-25\)' -and $_ -match 'About: User' }) | Should -BeNullOrEmpty
    }
    It 'works without a previous report' {
        (Invoke-Start @{ Demo = 'Problems'; PreviousState = "$TestDrive/none.json" }).Report | Should -Match 'No previous report'
    }
    It 'shows the report on the run page of Azure DevOps, and only the conclusion in the errors' {
        $env:TF_BUILD = 'True'
        try { $run = Invoke-Start @{ Demo = 'Problems' } } finally { $env:TF_BUILD = $null }
        $run.Log | Should -Match '##vso\[task\.uploadsummary\].*security-alerts\.md'
        $run.Log | Should -Match '##vso\[task\.logissue type=error\]Urgent incidents: 3'
    }
}

Describe 'A real run where nothing works' {
    BeforeAll {
        Mock -ModuleName Shared Invoke-WebRequest { throw [System.Net.Http.HttpRequestException]::new('jane.doe@example.com') }
        Mock -ModuleName Shared Start-Sleep {}
        InModuleScope Shared { function script:az { $global:LASTEXITCODE = 1; 'jane.doe@example.com' } }
        Set-Content "$TestDrive/settings.psd1" (Get-Content "$PSScriptRoot/../settings.psd1" -Raw).Replace('00000000-0000-0000-0000-000000000000', '11111111-0000-0000-0000-000000000000')
        $run = Invoke-Start @{ SettingsPath = "$TestDrive/settings.psd1"; FailOnCritical = $true }
    }
    AfterAll { InModuleScope Shared { Remove-Item function:az } }

    It 'never says that there is no alert' {
        $run.Code | Should -Be 1
        $run.Report | Should -Match '^\*\*This report is not complete\. No open alert was seen\.'
        foreach ($name in 'Microsoft Defender alerts', 'Microsoft Sentinel incidents', 'Administrator roles') { $run.Report | Should -Match "### Source not completed: $name" }
    }
    It 'shows no error message from outside' { $run.Log + $run.Report + (Get-Content $run.State -Raw) | Should -Not -Match 'jane' }
}

Describe 'A real run where everything answers' {
    BeforeAll {
        # The sample answers come through the real network function this time.
        $script:sampleAnswers = (Get-Content "$PSScriptRoot/../demo/common.json" -Raw | ConvertFrom-Json).replies
        $script:sentRequests = [System.Collections.Generic.List[object]]::new()
        Mock -ModuleName Shared Start-Sleep {}
        Mock -ModuleName Shared Invoke-WebRequest {
            $sentRequests.Add([pscustomobject]@{ Host = $Uri.Host; Method = "$Method"; Token = [System.Net.NetworkCredential]::new('', $Token).Password })
            foreach ($entry in $sampleAnswers) {
                if ($Uri.AbsoluteUri -like $entry.url) { return [pscustomobject]@{ StatusCode = 200; Content = ConvertTo-Json $entry.replies[0].body -Depth 20; Headers = @{} } }
            }
            throw "No answer for $Uri"
        }
        InModuleScope Shared { function script:az { $global:LASTEXITCODE = 0; "for $($args[3])" } }
        Set-Content "$TestDrive/settings.psd1" (Get-Content "$PSScriptRoot/../demo/settings.psd1" -Raw).Replace('00000000-0000-0000-0000-000000000000', '11111111-0000-0000-0000-000000000000')
        $run = Invoke-Start @{ SettingsPath = "$TestDrive/settings.psd1" }
    }
    AfterAll { InModuleScope Shared { Remove-Item function:az } }

    It 'reads every source completely' {
        [regex]::Matches($run.Log, '(?m)^Source \w+: Done').Count | Should -Be 6
        $run.Report | Should -Match 'Open alerts read: 40\.'
    }
    It 'sends only GET, to two addresses, each with its own token' {
        $sentRequests.Method | Sort-Object -Unique | Should -Be 'Get'
        $sentRequests | ForEach-Object { "$($_.Host) <- $($_.Token)" } | Sort-Object -Unique | Should -Be @(
            'graph.microsoft.com <- for https://graph.microsoft.com'
            'management.azure.com <- for https://management.azure.com/'
        )
    }
    It 'prints no token' { $run.Log + $run.Report + (Get-Content $run.State -Raw) | Should -Not -Match 'for https' }
}
