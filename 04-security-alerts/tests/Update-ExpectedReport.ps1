<#
.SYNOPSIS
    Writes the expected reports of the demo again. Use it only after a wanted change, then read the difference.
.DESCRIPTION
    If the title, score or rules of an incident changed, also correct the fingerprints of
    demo/ai-answer.*.json: they are in output/demo-problems/ai-request.json after a demo with -AiSummary.
#>
$folders = @{ Problems = 'problems'; SourceCannotRun = 'source-cannot-run' }
foreach ($demo in $folders.Keys) {
    foreach ($language in 'en', 'fr') {
        $output = Join-Path $PSScriptRoot "../output/expected-$demo-$language"
        & "$PSScriptRoot/../Start-SecurityAlerts.ps1" -Demo $demo -Language $language -OutputFolder $output 6>$null
        Copy-Item "$output/security-alerts.md" "$PSScriptRoot/../demo/$($folders[$demo])/expected.$language.md"
    }
}
