#Requires -Version 7.4
<#
.SYNOPSIS
    Compares the HR file with Entra ID and writes a report. It has no option to change anything.
.EXAMPLE
    ./Start-WeeklyComparison.ps1 -Demo
    Uses an invented tenant. No Azure account, no sign-in, no network.
.PARAMETER FailOnCritical
    Ends with code 1 if there is a critical item, so that Azure DevOps sends an email.
#>
[CmdletBinding()]
param(
    [switch] $Demo,
    [ValidateSet('en', 'fr')] [string] $Language,
    [string] $SettingsPath,
    [string] $EmployeesPath,
    [string] $OutputFolder,
    [switch] $FailOnCritical
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
# -Force: a terminal that is still open must not keep the functions of an older version.
Import-Module (Join-Path $PSScriptRoot '../shared/Shared.psd1') -Force
Import-Module (Join-Path $PSScriptRoot 'functions/Lifecycle.psd1') -Force

$folder = $Demo ? (Join-Path $PSScriptRoot 'demo') : $PSScriptRoot
$tenant = $Demo ? (Get-Content (Join-Path $folder 'tenant.json') -Raw | ConvertFrom-Json) : $null
if (-not $SettingsPath) { $SettingsPath = Join-Path $folder 'settings.psd1' }
if (-not $EmployeesPath) { $EmployeesPath = Join-Path $folder 'employees.csv' }
if (-not $OutputFolder) { $OutputFolder = Join-Path $PSScriptRoot ($Demo ? 'output/demo-comparison' : 'output') }

$settings = Import-LifecycleSetting -Path $SettingsPath
if ($Language) { $settings.Language = $Language }
$text = Import-PowerShellDataFile (Join-Path $PSScriptRoot "text/$($settings.Language).psd1")
$context = New-LifecycleContext -Settings $settings -Text $text -EmployeesPath $EmployeesPath -Tenant $tenant
Initialize-AccessToken -Context $context

$results = @(
    foreach ($check in 'Departures', 'Arrivals', 'Access', 'Accounts') {
        Invoke-Check -Context $context -Name $check -Path (Join-Path $PSScriptRoot "checks/$check.ps1")
    }
)
$comparison = Compare-Report -Context $context -Results $results
$report = ConvertTo-MarkdownReport -Context $context -Results $results -Comparison $comparison
$reportPath = Write-ReportFile -Folder $OutputFolder -Name 'weekly-comparison.md' -Content $report

$headline = $report.Split("`n")[0].Trim('*')
$critical = @($results | ForEach-Object { $_.Items } | Where-Object { $_.Level -eq 'Critical' }).Count

if ($Demo) { Write-Host "`n$report" }
Write-Host "`n$headline"
Write-Host "Report: $reportPath"
if ($env:TF_BUILD) {
    Write-Host "##vso[task.uploadsummary]$reportPath"
    if ($critical) { Write-Host "##vso[task.logissue type=error]$headline" }
}
exit ([int]($FailOnCritical -and $critical -gt 0))
