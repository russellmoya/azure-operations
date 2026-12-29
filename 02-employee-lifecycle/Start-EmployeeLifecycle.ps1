#Requires -Version 7.4
<#
.SYNOPSIS
    Compares the HR file with Entra ID and shows what to change: arrivals, role changes, departures.
    Changes nothing without -Apply.
.EXAMPLE
    ./Start-EmployeeLifecycle.ps1 -Demo Week
    Uses an invented tenant. No Azure account, no sign-in, no network.
.EXAMPLE
    ./Start-EmployeeLifecycle.ps1 -Demo Week -Apply
    Applies the plan to the invented tenant, then runs again to show that nothing is left.
.EXAMPLE
    ./Start-EmployeeLifecycle.ps1
    Shows the plan with settings.psd1, employees.csv and the sign-in of the Azure CLI. Changes nothing.
    If the tenant has Entra ID P2, this plan is only to read: the Azure CLI cannot see eligible administrators.
.PARAMETER Apply
    Makes the changes. Works only in the pipeline, in the approval environment, with -ApprovedPlan.
.PARAMETER Urgent
    Number of one person who leaves now. The HR file is not used.
.PARAMETER ApprovedPlan
    The plan.json file that a person approved. A change that is not in it is never made.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateSet('Week', 'TooManyDepartures', 'UrgentDeparture')] [string] $Demo,
    [switch] $Apply,
    [ValidatePattern('^E\d{4,15}$')] [string] $Urgent,
    [string] $ApprovedPlan,
    [ValidateSet('en', 'fr')] [string] $Language,
    [string] $SettingsPath,
    [string] $EmployeesPath,
    [string] $OutputFolder
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
# -Force: a terminal that is still open must not keep the functions of an older version.
Import-Module (Join-Path $PSScriptRoot '../shared/Shared.psd1') -Force
Import-Module (Join-Path $PSScriptRoot 'functions/Lifecycle.psd1') -Force

$tenant = $null
$folder = $PSScriptRoot
if ($Demo) {
    $folder = Join-Path $PSScriptRoot 'demo'
    $tenant = Get-Content (Join-Path $folder 'tenant.json') -Raw | ConvertFrom-Json
    if ($Demo -eq 'UrgentDeparture') { $Urgent = 'E1005' }
    if ($Demo -eq 'TooManyDepartures' -and -not $EmployeesPath) { $EmployeesPath = Join-Path $folder 'too-many-departures.csv' }
}
if (-not $SettingsPath) { $SettingsPath = Join-Path $folder 'settings.psd1' }
if (-not $EmployeesPath) { $EmployeesPath = Join-Path $folder 'employees.csv' }
if (-not $OutputFolder) { $OutputFolder = Join-Path $PSScriptRoot ($Demo ? "output/demo-$Demo" : 'output') }

$settings = Import-LifecycleSetting -Path $SettingsPath
if ($Language) { $settings.Language = $Language }
$text = Import-PowerShellDataFile (Join-Path $PSScriptRoot "text/$($settings.Language).psd1")
$context = New-LifecycleContext -Settings $settings -Text $text -Tenant $tenant
$task = $Urgent ? "urgent $Urgent" : 'file'

# "What if" is the default. This is decided once, here. Both conditions are needed: "-WhatIf:$false" alone changes nothing.
if (-not $Apply) { $WhatIfPreference = $true }
$isReal = $PSCmdlet.ShouldProcess((Get-Text -Context $context -Key 'Run.Target'), (Get-Text -Context $context -Key 'Run.Action')) -and $Apply
# From here, PowerShell must not print "What if" by itself: it would show whole objects, names included.
$WhatIfPreference = $false
$context.IsLocalPlan = -not $isReal -and -not $env:TF_BUILD

$plan = $null
$stop = ''
$reason = ''
try {
    # Before the sign-in: an empty setting or a computer that is not the pipeline stops here.
    Assert-Setting -Context $context -Name Domain, UsageLocation, Subscriptions, PassVault, Departments
    if ($isReal -and -not $Demo) { Assert-ApprovalEnvironment }
    $employees = $Urgent ? @() : @(Import-EmployeeFile -Path $EmployeesPath -Departments @($settings.Departments.Keys))
    Initialize-AccessToken -Context $context
    $plan = Get-LifecyclePlan -Context $context -Employees $employees -Urgent $Urgent
    if (-not $Urgent) { Assert-SafetyLimit -Plan $plan }

    $keys = @($plan.People | ForEach-Object { $_.Steps } | Where-Object { $_ -and $_.IsChange } | ForEach-Object Key)
    if ($isReal) {
        if (-not $Demo) {
            Assert-Approval -Context $context
            $keys = @(Import-ApprovedPlan -Context $context -Path $ApprovedPlan -Task $task)
        }
        $context.CanChange = $true
    }
    Invoke-LifecyclePlan -Context $context -Plan $plan -Approved $keys
}
catch {
    $stop = Get-StopText -Context $context -ErrorRecord $_
    $reason = Get-StopText -Context $context -ErrorRecord $_ -Short
}

$headline = Get-PlanHeadline -Context $context -Plan $plan -Stop $reason -Urgent:([bool]$Urgent)
$report = ConvertTo-PlanReport -Context $context -Headline $headline.Text -Plan $plan -Stop $stop

if ($Demo -and $context.CanChange) {
    # The same command again, on the tenant that was just changed.
    $again = Get-LifecyclePlan -Context $context -Employees $employees -Urgent $Urgent
    $left = @($again.People | ForEach-Object { $_.Steps } | Where-Object { $_ -and $_.IsChange }).Count
    $report += "`n$(Get-Text -Context $context -Key 'Run.Again' -Values $left)`n"
}

$reportPath = Write-ReportFile -Folder $OutputFolder -Name 'employee-lifecycle.md' -Content $report
if (-not $context.CanChange -and -not $context.EligibleUnknown -and -not $stop) {
    # This is what a person approves: people by number, steps and targets. No name, no secret.
    $approval = [ordered]@{ run = [string]$env:BUILD_BUILDID; task = $task; made = $context.Now; keys = $keys }
    $null = Write-ReportFile -Folder $OutputFolder -Name 'plan.json' -Content (ConvertTo-Json $approval)
}

if ($Demo) { Write-Host "`n$report" }
Write-Host "`n$($headline.Text)"
Write-Host "Report: $reportPath"

if ($env:TF_BUILD) {
    # Shows the report on the page of the run. The log itself only gets the conclusion.
    Write-Host "##vso[task.uploadsummary]$reportPath"
    $hasChanges = -not $context.CanChange -and -not $stop -and $keys.Count -gt 0
    Write-Host "##vso[task.setvariable variable=HasChanges;isOutput=true]$("$hasChanges".ToLowerInvariant())"
    if ($headline.IsBad) { Write-Host "##vso[task.logissue type=error]$($headline.Text)" }
}
exit ([int]$headline.IsBad)
