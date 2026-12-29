# Helpers of the tests. Everything is fictional, and nothing uses the network.
function New-AlertContext {
    param([hashtable] $Settings = @{}, [object[]] $Replies = @(), [string] $Language = 'en', [object] $PreviousState)

    $all = Import-PowerShellDataFile "$PSScriptRoot/../demo/settings.psd1"
    foreach ($key in $Settings.Keys) { $all[$key] = $Settings[$key] }
    $all.Rules = Import-PowerShellDataFile "$PSScriptRoot/../rules.psd1"
    $all.Rules.WordList = @{}
    foreach ($word in $all.Rules.KnownWords -split '\s+' | Where-Object { $_ }) { $all.Rules.WordList[$word] = $true }

    # Through JSON, to get the same types as real answers.
    $list = @(ConvertTo-Json -InputObject @($Replies | ForEach-Object { $_ }) -Depth 20 | ConvertFrom-Json)
    $text = Import-PowerShellDataFile "$PSScriptRoot/../text/$Language.psd1"
    New-CheckContext -Settings $all -Text $text -Now ([datetime]::new(2027, 1, 12, 14, 0, 0, [System.DateTimeKind]::Utc)) -PreviousState $PreviousState -DemoReplies $list
}

function Get-Id([int] $Number) { 'aaaa0000-0000-4000-8000-{0:d12}' -f $Number }

function New-User([int] $Number, [string] $Name = "person$Number") {
    [pscustomobject]@{ '@odata.type' = '#microsoft.graph.security.userEvidence'; userAccount = [pscustomobject]@{ azureAdUserId = Get-Id $Number; userPrincipalName = "$Name@example.com"; displayName = $Name } }
}
function New-Device([int] $Number, [string] $Name = "pc$Number") {
    [pscustomobject]@{ '@odata.type' = '#microsoft.graph.security.deviceEvidence'; azureAdDeviceId = Get-Id (1000 + $Number); mdeDeviceId = '{0:x40}' -f $Number; deviceDnsName = "$Name.example.com" }
}
function New-Address([string] $Address, [string] $Country) {
    [pscustomobject]@{ '@odata.type' = '#microsoft.graph.security.ipEvidence'; ipAddress = $Address; countryLetterCode = $Country }
}

$script:testAlertNumber = 0
function New-TestAlert {
    # An alert as our functions see it, after the reading.
    param([object] $Context, [object[]] $Evidence = @(), [double] $HoursAgo = 1, [string] $Severity = 'medium', [string] $Title = 'Suspicious activity', [string] $Product = 'microsoftDefenderForEndpoint', [string] $Detector = 'd1', [string] $Verdict, [bool] $Open = $true, [string] $Incident, [bool] $IsCopy, [string] $Category, [string] $Source = 'Defender')

    $script:testAlertNumber++
    $values = @{
        Id = "t$($script:testAlertNumber)"; Title = $Title; Severity = $Severity; Product = $Product; Detector = $Detector; Verdict = $Verdict
        Open = $Open; Created = $Context.Now.AddHours(-$HoursAgo); IncidentNumber = $Incident; IsCopy = $IsCopy; Categories = @($Category | Where-Object { $_ })
        Entities = @(Get-AlertEntity -Context $Context -Evidence $Evidence); Link = "https://security.microsoft.com/alerts/t$($script:testAlertNumber)"
    }
    New-AlertRecord -Context $Context -Source $Source @values
}

function New-SourceSet {
    # Sources that answered. $Usual = days ago of the sign-ins from CA with device pc1, for each user number.
    param([int[]] $Users = @(), [object[]] $Usual = @(10, 13, 17), [string] $Country = 'CA', [int] $Device = 1, [string[]] $Admins = @(), [object[]] $Changes = @(), [hashtable] $Status = @{}, [datetime] $Now = [datetime]::new(2027, 1, 12, 14, 0, 0, [System.DateTimeKind]::Utc))

    $data = @{
        Defender = @(); Sentinel = @(); Roles = $Admins; EligibleRoles = @()
        SignIns  = @(foreach ($user in $Users) { [pscustomobject]@{ User = Get-Id $user; Entries = @(foreach ($day in $Usual) { [pscustomobject]@{ Date = $Now.AddDays(-$day); Country = $Country; Device = Get-Id (1000 + $Device) } }) } })
        Changes  = @(foreach ($user in $Users) { [pscustomobject]@{ User = Get-Id $user; Entries = $Changes } })
    }
    $result = @{}
    foreach ($name in $data.Keys) { $result[$name] = [pscustomobject]@{ Name = $name; Status = $Status[$name] ?? 'Done'; Data = $data[$name]; Item = $null } }
    $result
}

function Get-TestIncident {
    # Runs the real functions on test alerts, from the entities to the score.
    param([object] $Context, [object[]] $Alerts, [hashtable] $Sources = (New-SourceSet))

    $entities = Resolve-AlertEntity -Alerts $Alerts
    foreach ($incident in Group-Alert -Context $Context -Alerts @($Alerts | Where-Object Open) -Entities $entities) {
        $incident.Facts = Get-IncidentFact -Context $Context -Incident $incident -Entities $entities -Sources $Sources -History @($Alerts | Where-Object { -not $_.Open })
        $result = Get-IncidentScore -Context $Context -Incident $incident
        $incident.Score = $result.Score
        $incident.Level = $result.Level
        $incident.Kind = $result.Kind
        $incident.Reasons = $result.Reasons
        $incident
    }
}
