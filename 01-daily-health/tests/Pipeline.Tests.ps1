BeforeAll {
    $pipeline = Get-Content "$PSScriptRoot/../pipeline.yml" -Raw
    $workflow = Get-Content "$PSScriptRoot/../../.github/workflows/pull-request.yml" -Raw
    # Without the comments, so that a word in an explanation does not count.
    $steps = $pipeline -replace '(?m)^\s*#.*$', ''
}

Describe 'pipeline.yml' {
    It 'is ready before 7:00 in Montreal on every weekday of two years' {
        $cron = [regex]::Matches($steps, "cron: '(\d+) (\d+) \* \* 1-5'")
        $cron.Count | Should -Be 1
        $zone = [System.TimeZoneInfo]::FindSystemTimeZoneById('America/Toronto')
        $hours = foreach ($day in 0..730) {
            $utc = [datetime]::new(2027, 1, 1, [int]$cron[0].Groups[2].Value, [int]$cron[0].Groups[1].Value, 0, [System.DateTimeKind]::Utc).AddDays($day)
            if ($utc.DayOfWeek -in 'Saturday', 'Sunday') { continue }
            $local = [System.TimeZoneInfo]::ConvertTimeFromUtc($utc, $zone)
            $local.DayOfWeek | Should -Be $utc.DayOfWeek
            # 30 minutes is the longest run that the pipeline allows.
            $local.AddMinutes(30).TimeOfDay | Should -BeLessThan ([timespan]'07:00')
            $local.ToString('HH:mm')
        }
        $hours | Sort-Object -Unique | Should -Be '05:10', '06:10'
        $steps | Should -Match 'timeoutInMinutes: 30'
    }
    It 'runs even when the code has not changed, and never for a push or a pull request' {
        $steps | Should -Match '(?m)^\s+always: true'
        $steps | Should -Match '(?m)^trigger: none'
        $steps | Should -Match '(?m)^pr: none'
    }
    It 'uses only known tasks, and no script written inside the file' {
        $tasks = [regex]::Matches($steps, 'task: (\S+)') | ForEach-Object { $_.Groups[1].Value }
        $tasks | Should -Be 'DownloadPipelineArtifact@2', 'AzureCLI@2', 'PublishPipelineArtifact@1'
        $steps | Should -Not -Match '(?m)^\s*-?\s*(script|bash|pwsh|powershell|inlineScript|template)\s*:'
        [regex]::Matches($steps, 'scriptPath: (\S+)').ForEach({ $_.Groups[1].Value }) | Should -Be '01-daily-health/Start-DailyHealth.ps1'
    }
    It 'passes options that the script knows' {
        $known = (Get-Command "$PSScriptRoot/../Start-DailyHealth.ps1").Parameters.Keys
        $used = [regex]::Matches($steps, '(?m)^\s+-([A-Z]\w+)') | ForEach-Object { $_.Groups[1].Value }
        $used | Should -Be 'PreviousState', 'OutputFolder', 'FailOnCritical'
        $used | Should -BeIn $known
    }
    It 'fails on a critical item, but still keeps the report' {
        $steps | Should -Match '-FailOnCritical'
        # Without a report there is nothing to keep, and a second error would only hide the first one.
        $steps | Should -Match "(?s)PublishPipelineArtifact@1.*condition: and\(succeededOrFailed\(\), eq\(variables\['ReportWritten'\], 'true'\)\)"
        Get-Content "$PSScriptRoot/../Start-DailyHealth.ps1" -Raw | Should -Match 'variable=ReportWritten\]true'
        $steps | Should -Match 'allowFailedBuilds: true'
    }
}

Describe 'pull-request.yml' {
    It 'cannot reach Azure and can only read the code' {
        $workflow | Should -Not -Match 'id-token|azure/|secrets\.|: write'
        $workflow | Should -Match '(?m)^permissions:\s+contents: read\s*$'
        $workflow | Should -Not -Match 'pull_request_target'
    }
    It 'uses actions fixed to one exact version' {
        $uses = [regex]::Matches($workflow, 'uses: (\S+)') | ForEach-Object { $_.Groups[1].Value }
        $uses | Should -Not -BeNullOrEmpty
        $uses | ForEach-Object { $_ | Should -Match '@[0-9a-f]{40}$' }
    }
}
