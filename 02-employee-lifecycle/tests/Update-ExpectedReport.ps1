<#
.SYNOPSIS
    Writes the expected reports of the demo again. Use it only after a wanted change, then read the difference.
#>
foreach ($language in 'en', 'fr') {
    foreach ($run in @(
            @{ Name = 'week'; Script = 'Start-EmployeeLifecycle'; Options = @{ Demo = 'Week' } }
            @{ Name = 'week-applied'; Script = 'Start-EmployeeLifecycle'; Options = @{ Demo = 'Week'; Apply = $true } }
            @{ Name = 'too-many-departures'; Script = 'Start-EmployeeLifecycle'; Options = @{ Demo = 'TooManyDepartures' } }
            @{ Name = 'urgent-departure'; Script = 'Start-EmployeeLifecycle'; Options = @{ Demo = 'UrgentDeparture'; Apply = $true } }
            @{ Name = 'comparison'; Script = 'Start-WeeklyComparison'; Options = @{ Demo = $true } }
        )) {
        $options = $run.Options
        $output = Join-Path $PSScriptRoot "../output/expected-$($run.Name)-$language"
        & "$PSScriptRoot/../$($run.Script).ps1" @options -Language $language -OutputFolder $output 6>$null
        Copy-Item "$output/*.md" "$PSScriptRoot/../demo/expected/$($run.Name).$language.md"
    }
}
