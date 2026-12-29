<#
.SYNOPSIS
    Writes the expected reports of the demo again. Use it only after a wanted change, then read the difference.
#>
$folders = @{ AllFine = 'all-fine'; Problems = 'problems'; CheckCannotRun = 'check-cannot-run' }
foreach ($demo in $folders.Keys) {
    foreach ($language in 'en', 'fr') {
        $output = Join-Path $PSScriptRoot "../output/expected-$demo-$language"
        & "$PSScriptRoot/../Start-DailyHealth.ps1" -Demo $demo -Language $language -OutputFolder $output 6>$null
        Copy-Item "$output/daily-health.md" "$PSScriptRoot/../demo/$($folders[$demo])/expected.$language.md"
    }
}
