#Requires -Version 7.4
<#
.SYNOPSIS
    Checks the health of Azure and Microsoft 365 and writes a report. Read-only.
.EXAMPLE
    ./Start-DailyHealth.ps1 -Demo Problems
    Uses sample data. No Azure account, no sign-in, no network.
.EXAMPLE
    ./Start-DailyHealth.ps1
    Uses settings.psd1 and the sign-in of the Azure CLI on this computer.
.PARAMETER PreviousState
    The state.json file of the previous report. By default, the one in the output folder.
.PARAMETER FailOnCritical
    Ends with code 1 if there is a critical item, so that Azure DevOps sends an email.
#>
[CmdletBinding()]
param(
    [ValidateSet('AllFine', 'Problems', 'CheckCannotRun')] [string] $Demo,
    [ValidateSet('en', 'fr')] [string] $Language,
    [string] $SettingsPath,
    [string] $OutputFolder,
    [string] $PreviousState,
    [switch] $FailOnCritical
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '../shared/Shared.psd1')

$checksFolder = Join-Path $PSScriptRoot 'checks'
$now = Get-Date
$replies = $null

if ($Demo) {
    $demoFolder = Join-Path $PSScriptRoot 'demo'
    $names = @{ AllFine = 'all-fine'; Problems = 'problems'; CheckCannotRun = 'check-cannot-run' }
    $exampleFolder = Join-Path $demoFolder $names[$Demo]
    $example = Get-Content (Join-Path $exampleFolder 'example.json') -Raw | ConvertFrom-Json
    $common = Get-Content (Join-Path $demoFolder 'common.json') -Raw | ConvertFrom-Json

    # The first matching answer wins, so an example only holds what differs from a good day.
    $replies = @($example.replies) + @($common.replies)
    $now = $common.now
    if (-not $SettingsPath) { $SettingsPath = Join-Path $demoFolder 'settings.psd1' }
    if (-not $OutputFolder) { $OutputFolder = Join-Path $PSScriptRoot "output/demo-$($names[$Demo])" }
    if (-not $PreviousState) { $PreviousState = Join-Path $exampleFolder 'previous.json' }
}
else {
    if (-not $SettingsPath) { $SettingsPath = Join-Path $PSScriptRoot 'settings.psd1' }
    if (-not $OutputFolder) { $OutputFolder = Join-Path $PSScriptRoot 'output' }
    if (-not $PreviousState) { $PreviousState = Join-Path $OutputFolder 'state.json' }
}

$settings = Import-Setting -Path $SettingsPath -ChecksFolder $checksFolder
if ($Language) { $settings.Language = $Language }

# Azure DevOps tells the pipeline its own organisation and project. They are used if the settings give none.
$devOps = $settings.AzureDevOps
if (-not $devOps['OrganizationUrl'] -and -not $devOps['Project']) {
    $devOps['OrganizationUrl'] = $env:SYSTEM_COLLECTIONURI
    $devOps['Project'] = $env:SYSTEM_TEAMPROJECT
}

$previous = Import-PreviousState -Path $PreviousState
if ($Demo -and $previous) {
    # The sample reports hold their texts in both languages.
    foreach ($item in $previous.items | Where-Object { $_.what -isnot [string] }) { $item.what = $item.what.($settings.Language) }
}

$options = @{
    Settings      = $settings
    Text          = Import-PowerShellDataFile (Join-Path $PSScriptRoot "text/$($settings.Language).psd1")
    Now           = $now
    PreviousState = $previous
    DemoReplies   = $replies
    OwnPipelineId = $env:SYSTEM_DEFINITIONID
}
$context = New-CheckContext @options
Initialize-AccessToken -Context $context

$results = @(
    foreach ($check in $settings.Checks) {
        Invoke-Check -Context $context -Name $check.Name -Path (Join-Path $checksFolder "$($check.Name).ps1") -Enabled $check.Enabled
    }
)
$comparison = Compare-Report -Context $context -Results $results
$summary = & (Join-Path $PSScriptRoot 'summary/Add-AiSummary.ps1') -Context $context -Results $results
$report = ConvertTo-MarkdownReport -Context $context -Results $results -Comparison $comparison -Summary $summary

$reportPath = Write-ReportFile -Folder $OutputFolder -Name 'daily-health.md' -Content $report
$null = Write-ReportFile -Folder $OutputFolder -Name 'state.json' -Content (ConvertTo-Json $comparison.State -Depth 5)

$headline = $report.Split("`n")[0].Trim('*')
$critical = @($results | ForEach-Object { $_.Items } | Where-Object { $_.Level -eq 'Critical' }).Count

if ($Demo) { Write-Host "`n$report" }
Write-Host "`n$headline"
Write-Host "Report: $reportPath"

if ($env:TF_BUILD) {
    # Shows the report on the page of the run. The log itself only gets the conclusion.
    Write-Host "##vso[task.uploadsummary]$reportPath"
    # The next step keeps the report for tomorrow, but only if there is one.
    Write-Host '##vso[task.setvariable variable=ReportWritten]true'
    if ($critical) { Write-Host "##vso[task.logissue type=error]$headline" }
}
# Always an explicit code. Otherwise the Azure CLI task would use the code of the last
# command, and a failed sign-in for a check that is off would fail the run.
exit ([int]($FailOnCritical -and $critical -gt 0))
