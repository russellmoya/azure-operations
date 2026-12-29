#Requires -Version 7.4
<#
.SYNOPSIS
    Reads the alerts of Microsoft Defender and Sentinel, groups and ranks them, and writes a report. Read-only.
.DESCRIPTION
    Actions are proposals only. Nothing is blocked, closed or changed.
.EXAMPLE
    ./Start-SecurityAlerts.ps1 -Demo Problems
    Uses 40 fictional alerts. No Azure account, no sign-in, no network.
.EXAMPLE
    ./Start-SecurityAlerts.ps1 -Demo Problems -AiSummary
    The same, with a saved AI answer.
.PARAMETER PreviousState
    The state.json file of the previous report. By default, the one in the output folder.
.PARAMETER AiSummary
    Writes ai-request.json, with names and addresses masked. No AI service is called.
.PARAMETER AiAnswerPath
    A saved answer to ai-request.json. Its texts are added to the report, and change nothing else.
.PARAMETER FailOnCritical
    Ends with code 1 if there is a critical item, so that Azure DevOps sends an email.
#>
[CmdletBinding()]
param(
    [ValidateSet('Problems', 'SourceCannotRun')] [string] $Demo,
    [ValidateSet('en', 'fr')] [string] $Language,
    [string] $SettingsPath,
    [string] $OutputFolder,
    [string] $PreviousState,
    [switch] $AiSummary,
    [string] $AiAnswerPath,
    [switch] $FailOnCritical
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '../shared/Shared.psd1')
Import-Module (Join-Path $PSScriptRoot 'functions/SecurityAlerts.psm1')

$now = Get-Date
$replies = $null
$demoFolder = Join-Path $PSScriptRoot 'demo'

if ($Demo) {
    $names = @{ Problems = 'problems'; SourceCannotRun = 'source-cannot-run' }
    $exampleFolder = Join-Path $demoFolder $names[$Demo]
    $example = Get-Content (Join-Path $exampleFolder 'example.json') -Raw | ConvertFrom-Json
    $common = Get-Content (Join-Path $demoFolder 'common.json') -Raw | ConvertFrom-Json

    # The first matching answer wins, so an example only holds what differs from the common file.
    $replies = @($example.replies) + @($common.replies)
    $now = $common.now
    if (-not $SettingsPath) { $SettingsPath = Join-Path $demoFolder 'settings.psd1' }
    if (-not $OutputFolder) { $OutputFolder = Join-Path $PSScriptRoot "output/demo-$($names[$Demo])" }
    if (-not $PreviousState) { $PreviousState = Join-Path $demoFolder 'previous.json' }
}
else {
    if (-not $SettingsPath) { $SettingsPath = Join-Path $PSScriptRoot 'settings.psd1' }
    if (-not $OutputFolder) { $OutputFolder = Join-Path $PSScriptRoot 'output' }
    if (-not $PreviousState) { $PreviousState = Join-Path $OutputFolder 'state.json' }
}

$settings = Import-AlertSetting -Path $SettingsPath -AllowExample:([bool]$Demo)
if ($Language) { $settings.Language = $Language }
$settings.Rules = Import-PowerShellDataFile (Join-Path $PSScriptRoot 'rules.psd1')
$settings.Rules.WordList = @{}
foreach ($word in $settings.Rules.KnownWords -split '\s+' | Where-Object { $_ }) { $settings.Rules.WordList[$word] = $true }

$options = @{
    Settings      = $settings
    Text          = Import-PowerShellDataFile (Join-Path $PSScriptRoot "text/$($settings.Language).psd1")
    Now           = $now
    PreviousState = Import-PreviousState -Path $PreviousState
    DemoReplies   = $replies
}
$context = New-CheckContext @options
Initialize-AccessToken -Context $context

# 1. Read the alerts, open and closed
$sources = @{}
foreach ($name in 'Defender', 'Sentinel') { $sources[$name] = Read-AlertSource -Context $context -Name $name }
$alerts = @(Merge-AlertList -Alerts (@($sources.Defender.Data) + @($sources.Sentinel.Data)))
$entities = Resolve-AlertEntity -Alerts $alerts
$open = @($alerts | Where-Object Open)
$history = @($alerts | Where-Object { -not $_.Open })

# 2. Read the context of the users in the open alerts
$users = @(Get-UserToVerify -Alerts $open -Entities $entities)
$verified = @($users | Select-Object -First $settings.Limits.MaxUsers)
foreach ($name in 'Roles', 'EligibleRoles', 'SignIns', 'Changes') { $sources[$name] = Read-AlertSource -Context $context -Name $name -Users $verified }

# 3. Group, explain and rank
$incidents = @(Group-Alert -Context $context -Alerts $open -Entities $entities)
$missing = @(Find-MissingAlert -Alerts $open -Incidents $incidents)
$incidents += @($missing | ForEach-Object { New-Incident -Alerts $_ })
foreach ($incident in $incidents) {
    $incident.Facts = Get-IncidentFact -Context $context -Incident $incident -Entities $entities -Sources $sources -History $history
    $result = Get-IncidentScore -Context $context -Incident $incident
    $incident.Score = $result.Score
    $incident.Level = $result.Level
    $incident.Kind = $result.Kind
    $incident.Reasons = $result.Reasons
}
$incidents = @($incidents | Sort-Object { - $_.Score }, First, { $_.Alerts[0].Id })

# 4. Write the report
$ordered = @($sources.Defender, $sources.Sentinel, $sources.Roles, $sources.EligibleRoles, $sources.SignIns, $sources.Changes)
$problems = @($ordered | Where-Object Item | ForEach-Object Item)
if ($missing) {
    $problems += New-ReportItem -Context $context -Check 'Defender' -Level Critical -Id 'missing-alerts' -Text 'Missing' -Values $missing.Count
}
$state = Update-IncidentChange -Context $context -Incidents $incidents -KeepPrevious ('Failed' -in $sources.Defender.Status, $sources.Sentinel.Status)
$aliases = New-AliasTable -Context $context -Incidents $incidents -Entities $entities

$ai = $null
if ($settings.AiSummary -or $AiSummary) {
    $request = New-AiRequest -Context $context -Incidents $incidents -Aliases $aliases
    $null = Write-ReportFile -Folder $OutputFolder -Name 'ai-request.json' -Content (ConvertTo-Json $request -Depth 8)
    if ($Demo -and -not $AiAnswerPath) { $AiAnswerPath = Join-Path $demoFolder "ai-answer.$($settings.Language).json" }
    $ai = Import-AiAnswer -Context $context -Request $request -Path $AiAnswerPath
}

$parts = @{
    Incidents = $incidents
    Sources   = $ordered
    Problems  = $problems
    Aliases   = $aliases
    Ai        = $ai
    Counts    = @{
        Open      = $open.Count
        Closed    = $history.Count
        NoVerdict = @($history | Where-Object Verdict -EQ 'None').Count
        UsersLeft = $users.Count - $verified.Count
    }
}
$report = ConvertTo-AlertReport -Context $context @parts
$reportPath = Write-ReportFile -Folder $OutputFolder -Name 'security-alerts.md' -Content $report
$null = Write-ReportFile -Folder $OutputFolder -Name 'state.json' -Content (ConvertTo-Json $state -Depth 3)

# Fixed texts and numbers only: a title in the log could send a command to Azure DevOps.
$headline = $report.Split("`n")[0].Trim('*')
$critical = @($incidents | Where-Object Level -EQ 'Critical').Count + $problems.Count

if ($Demo) { Write-Host "`n$report" }
Write-Host "`n$headline"
Write-Host "Report: $reportPath"

if ($env:TF_BUILD) {
    # Shows the report on the page of the run. The log itself only gets the conclusion.
    Write-Host "##vso[task.uploadsummary]$reportPath"
    if ($critical) { Write-Host "##vso[task.logissue type=error]$headline" }
}
# Always an explicit code. Otherwise the Azure CLI task would use the code of the last command.
exit ([int]($FailOnCritical -and $critical -gt 0))
