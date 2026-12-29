#Requires -Version 7.4
<#
.SYNOPSIS
    Finds unusual costs, unused resources and unused licences, and writes a report. Read-only.
.EXAMPLE
    ./Start-CostReview.ps1 -Demo Savings
    Uses sample data. No Azure account, no sign-in, no network.
.EXAMPLE
    ./Start-CostReview.ps1
    Uses settings.psd1 and the sign-in of the Azure CLI on this computer.
.PARAMETER FollowUpPath
    The decisions of the team. By default, follow-up.psd1.
.PARAMETER PreviousState
    The state.json file of the previous report. By default, the one in the output folder.
.PARAMETER FailOnCritical
    Ends with code 1 if there is a critical item, so that Azure DevOps sends an email.
#>
[CmdletBinding()]
param(
    [ValidateSet('AllFine', 'Savings', 'CheckCannotRun')] [string] $Demo,
    [ValidateSet('en', 'fr')] [string] $Language,
    [string] $SettingsPath,
    [string] $FollowUpPath,
    [string] $OutputFolder,
    [string] $PreviousState,
    [switch] $FailOnCritical
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '../shared/Shared.psd1')
Import-Module (Join-Path $PSScriptRoot 'functions/Costs.psd1')

$checksFolder = Join-Path $PSScriptRoot 'checks'
$folder = $PSScriptRoot
$now = Get-Date
$replies = $null

if ($Demo) {
    $names = @{ AllFine = 'all-fine'; Savings = 'savings'; CheckCannotRun = 'check-cannot-run' }
    $folder = Join-Path $PSScriptRoot "demo/$($names[$Demo])"
    $example = Get-Content (Join-Path $folder 'example.json') -Raw | ConvertFrom-Json
    $common = Get-Content (Join-Path $PSScriptRoot 'demo/common.json') -Raw | ConvertFrom-Json
    $now = $common.now
    $replies = @(New-DemoReply -Samples $example, $common -Now $now)
    if (-not $SettingsPath) { $SettingsPath = Join-Path $PSScriptRoot 'demo/settings.psd1' }
    if (-not $OutputFolder) { $OutputFolder = Join-Path $PSScriptRoot "output/demo-$($names[$Demo])" }
    if (-not $PreviousState) { $PreviousState = Join-Path $folder 'previous.json' }
}
if (-not $SettingsPath) { $SettingsPath = Join-Path $PSScriptRoot 'settings.psd1' }
if (-not $FollowUpPath) { $FollowUpPath = Join-Path $folder 'follow-up.psd1' }
if (-not $OutputFolder) { $OutputFolder = Join-Path $PSScriptRoot 'output' }
if (-not $PreviousState) { $PreviousState = Join-Path $OutputFolder 'state.json' }

$settings = Import-CostSetting -Path $SettingsPath -ChecksFolder $checksFolder
if ($Language) { $settings.Language = $Language }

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
}
$context = New-CheckContext @options
$context.Resources['/decisions'] = @(Import-FollowUp -Path $FollowUpPath)
$context.Resources['/included'] = Import-PowerShellDataFile (Join-Path $PSScriptRoot 'included-licences.psd1')
Initialize-AccessToken -Context $context

$results = @(
    foreach ($check in $settings.Checks) {
        Invoke-Check -Context $context -Name $check.Name -Path (Join-Path $checksFolder "$($check.Name).ps1") -Enabled $check.Enabled
    }
)
$comparison = Compare-Report -Context $context -Results $results
$report = ConvertTo-CostReport -Context $context -Results $results -Comparison $comparison
$state = Get-ReportState -Context $context -Results $results -Comparison $comparison

$reportPath = Write-ReportFile -Folder $OutputFolder -Name 'costs-and-licences.md' -Content $report
$null = Write-ReportFile -Folder $OutputFolder -Name 'state.json' -Content (ConvertTo-Json $state -Depth 5)

$headline = $report.Split("`n")[0].Trim('*')
$critical = @($results | ForEach-Object { $_.Items } | Where-Object { $_.Level -eq 'Critical' }).Count

if ($Demo) { Write-Host "`n$report" }
Write-Host "`n$headline"
Write-Host "Report: $reportPath"

if ($env:TF_BUILD) {
    # Shows the report on the page of the run. The log itself only gets the conclusion.
    Write-Host "##vso[task.uploadsummary]$reportPath"
    # The next step keeps the report for next week, but only if there is one.
    Write-Host '##vso[task.setvariable variable=ReportWritten]true'
    if ($critical) { Write-Host "##vso[task.logissue type=error]$headline" }
}
# Always an explicit code. Otherwise the Azure CLI task would use the code of the last command.
exit ([int]($FailOnCritical -and $critical -gt 0))
