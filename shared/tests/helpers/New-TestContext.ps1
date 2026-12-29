function New-TestContext {
    <#
    .SYNOPSIS
        Builds a context with the real texts and sample answers. Never uses the network.
    #>
    param(
        [object[]] $Replies = @(),
        [object] $PreviousState,
        [string] $Language = 'en',
        [string] $OwnPipelineId,
        [hashtable] $Settings = @{}
    )

    $all = @{
        Language       = $Language
        TimeZone       = 'America/Toronto'
        SubscriptionId = '00000000-0000-0000-0000-000000000000'
        ResourceGroups = @('rg-test')
        Regions        = @('canadacentral')
        Apps           = @(@{ Name = 'Shop'; Address = 'https://shop.example.com/' })
        AzureDevOps    = @{ OrganizationUrl = 'https://dev.azure.com/example'; Project = 'demo'; Ignore = @() }
        Microsoft365   = @{ Services = @() }
        Limits         = @{ ExpirationDays = 30; ExpirationCriticalDays = 7; OldExpiredDays = 30; AppMaxSeconds = 3; SecondTryWaitSeconds = 20 }
        AiSummary      = $false
        Checks         = @()
    }
    foreach ($key in $Settings.Keys) { $all[$key] = $Settings[$key] }

    $text = Import-PowerShellDataFile "$PSScriptRoot/../../../01-daily-health/text/$Language.psd1"
    # Lists inside lists are flattened. Then through JSON, to get the same types as real answers.
    $flat = @($Replies | ForEach-Object { $_ })
    $list = @(ConvertTo-Json -InputObject $flat -Depth 20 | ConvertFrom-Json)
    New-CheckContext -Settings $all -Text $text -Now ([datetime]::new(2027, 1, 12, 10, 10, 0, [System.DateTimeKind]::Utc)) -PreviousState $PreviousState -DemoReplies $list -OwnPipelineId $OwnPipelineId
}

function New-PreviousState {
    param([object[]] $Items = @(), [string] $Date = '2027-01-11T10:10:00Z', [hashtable] $Checks = @{ Backups = $Date; Pipelines = $Date })
    $defaults = @{ check = 'Backups'; level = 'Critical'; what = 'Old item'; since = $null; firstSeen = $Date; cannotRun = $false }
    $list = foreach ($item in $Items) {
        $copy = $defaults.Clone()
        foreach ($key in $item.Keys) { $copy[$key] = $item[$key] }
        [pscustomobject]$copy
    }
    [pscustomobject]@{ version = 1; date = $Date; checks = [pscustomobject]$Checks; items = @($list) }
}
