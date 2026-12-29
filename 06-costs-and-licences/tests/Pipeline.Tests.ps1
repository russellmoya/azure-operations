BeforeAll {
    $pipeline = Get-Content "$PSScriptRoot/../pipeline.yml" -Raw
    # Without the comments, so that a word in an explanation does not count.
    $steps = $pipeline -replace '(?m)^\s*#.*$', ''
}

Describe 'pipeline.yml' {
    It 'is ready before 7:00 in Montreal on every Monday of two years, and ends before the daily report starts' {
        $cron = [regex]::Matches($steps, "cron: '(\d+) (\d+) \* \* 1'")
        $cron.Count | Should -Be 1
        $daily = [regex]::Match((Get-Content "$PSScriptRoot/../../01-daily-health/pipeline.yml" -Raw), "cron: '(\d+) (\d+) \* \* 1-5'")
        $zone = [System.TimeZoneInfo]::FindSystemTimeZoneById('America/Toronto')
        $hours = foreach ($week in 0..104) {
            # January 4, 2027 is a Monday. 30 minutes is the longest run that the pipeline allows.
            $utc = [datetime]::new(2027, 1, 4, [int]$cron[0].Groups[2].Value, [int]$cron[0].Groups[1].Value, 0, [System.DateTimeKind]::Utc).AddDays(7 * $week)
            $utc.AddMinutes(30).TimeOfDay | Should -BeLessOrEqual ([timespan]::new([int]$daily.Groups[2].Value, [int]$daily.Groups[1].Value, 0))
            $local = [System.TimeZoneInfo]::ConvertTimeFromUtc($utc, $zone)
            $local.DayOfWeek | Should -Be 'Monday'
            $local.AddMinutes(30).TimeOfDay | Should -BeLessThan ([timespan]'07:00')
            $local.ToString('HH:mm')
        }
        $hours | Sort-Object -Unique | Should -Be '04:20', '05:20'
        $steps | Should -Match 'timeoutInMinutes: 30'
    }
    It 'runs even when the code has not changed, and never for a push or a pull request' {
        $steps | Should -Match '(?m)^\s+always: true'
        $steps | Should -Match '(?m)^trigger: none'
        $steps | Should -Match '(?m)^pr: none'
    }
    It 'uses only known tasks, no secret, and no script written inside the file' {
        $tasks = [regex]::Matches($steps, 'task: (\S+)') | ForEach-Object { $_.Groups[1].Value }
        $tasks | Should -Be 'DownloadPipelineArtifact@2', 'AzureCLI@2', 'PublishPipelineArtifact@1'
        $steps | Should -Not -Match '(?m)^\s*-?\s*(script|bash|pwsh|powershell|inlineScript|template|env|variables)\s*:'
        [regex]::Matches($steps, 'scriptPath: (\S+)').ForEach({ $_.Groups[1].Value }) | Should -Be '06-costs-and-licences/Start-CostReview.ps1'
    }
    It 'passes options that the script knows' {
        $known = (Get-Command "$PSScriptRoot/../Start-CostReview.ps1").Parameters.Keys
        $used = [regex]::Matches($steps, '(?m)^\s+-([A-Z]\w+)') | ForEach-Object { $_.Groups[1].Value }
        $used | Should -Be 'PreviousState', 'OutputFolder', 'FailOnCritical'
        $used | Should -BeIn $known
    }
    It 'fails on a critical item, but still keeps the report' {
        $steps | Should -Match "(?s)PublishPipelineArtifact@1.*condition: and\(succeededOrFailed\(\), eq\(variables\['ReportWritten'\], 'true'\)\)"
        Get-Content "$PSScriptRoot/../Start-CostReview.ps1" -Raw | Should -Match 'variable=ReportWritten\]true'
        $steps | Should -Match 'allowFailedBuilds: true'
    }
}
