BeforeAll {
    $pipeline = Get-Content "$PSScriptRoot/../pipeline.yml" -Raw
    # Without the comments, so that a word in an explanation does not count.
    $steps = $pipeline -replace '(?m)^\s*#.*$', ''
}

Describe 'pipeline.yml' {
    It 'runs every 4 hours, from Monday to Friday' {
        $cron = [regex]::Matches($steps, "cron: '0 ([\d,]+) \* \* 1-5'")
        $cron.Count | Should -Be 1
        $hours = @($cron[0].Groups[1].Value.Split(',') | ForEach-Object { [int]$_ })
        $hours | Should -HaveCount 6
        for ($i = 0; $i -lt 6; $i++) { ($hours[($i + 1) % 6] - $hours[$i] + 24) % 24 | Should -Be 4 }
    }
    It 'gives the right hours of Montreal in its comments' {
        $zone = [System.TimeZoneInfo]::FindSystemTimeZoneById('America/Toronto')
        foreach ($season in @{ Name = 'winter'; Month = 1 }, @{ Name = 'summer'; Month = 7 }) {
            $line = [regex]::Match($pipeline, "Montreal, $($season.Name) \(UTC-\d\) (.+)").Groups[1].Value
            $shown = @([regex]::Matches($line, '\d+:\d\d').Value)
            $real = foreach ($hour in 2, 6, 10, 14, 18, 22) { [System.TimeZoneInfo]::ConvertTimeFromUtc([datetime]::new(2027, $season.Month, 13, $hour, 0, 0, [System.DateTimeKind]::Utc), $zone).ToString('H:mm') }
            $shown | Should -Be $real
        }
    }
    It 'runs even when the code has not changed, and never for a push or a pull request' {
        $steps | Should -Match '(?m)^\s+always: true'
        $steps | Should -Match '(?m)^trigger: none'
        $steps | Should -Match '(?m)^pr: none'
    }
    It 'uses only known tasks, and no script written inside the file' {
        [regex]::Matches($steps, 'task: (\S+)') | ForEach-Object { $_.Groups[1].Value } | Should -Be 'DownloadPipelineArtifact@2', 'AzureCLI@2', 'PublishPipelineArtifact@1'
        $steps | Should -Not -Match '(?m)^\s*-?\s*(script|bash|pwsh|powershell|inlineScript|template)\s*:'
        [regex]::Matches($steps, 'scriptPath: (\S+)').ForEach({ $_.Groups[1].Value }) | Should -Be '04-security-alerts/Start-SecurityAlerts.ps1'
    }
    It 'passes options that the script knows, and never turns the AI on' {
        $used = [regex]::Matches($steps, '(?m)^\s+-([A-Z]\w+)') | ForEach-Object { $_.Groups[1].Value }
        $used | Should -Be 'PreviousState', 'OutputFolder', 'FailOnCritical'
        $used | Should -BeIn (Get-Command "$PSScriptRoot/../Start-SecurityAlerts.ps1").Parameters.Keys
    }
    It 'has its own sign-in, and keeps the report after an urgent incident' {
        $steps | Should -Match 'azureSubscription: azure-security-alerts'
        $steps | Should -Match '(?s)PublishPipelineArtifact@1.*condition: succeededOrFailed\(\)'
        $steps | Should -Match 'allowFailedBuilds: true'
    }
}
