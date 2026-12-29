function New-CostTestContext {
    <#
    .SYNOPSIS
        Builds a context with the settings and the sample data of the demo. Never uses the network.
    .PARAMETER Costs
        Short cost lines: id, service, perDay, and if needed from, to, tags, type, frequency, currency.
    .PARAMETER Settings
        Only what is different from demo/settings.psd1, such as @{ Azure = @{ Budget = 10 } }.
    .PARAMETER Alone
        Without the sample data of the demo: only the given lines exist, and no resource is known.
    #>
    param(
        [object[]] $Costs = @(),
        [object[]] $Loads = @(),
        [object[]] $Replies = @(),
        [object[]] $Decisions = @(),
        [string] $Now = '2027-01-18T09:20:00Z',
        [object] $PreviousState,
        [hashtable] $Settings = @{},
        [string] $Language = 'en',
        [switch] $Alone
    )

    $all = Import-PowerShellDataFile "$PSScriptRoot/../../demo/settings.psd1"
    foreach ($key in $Settings.Keys) {
        if ($all[$key] -is [hashtable]) { foreach ($name in $Settings[$key].Keys) { $all[$key][$name] = $Settings[$key][$name] } }
        else { $all[$key] = $Settings[$key] }
    }
    $all.Language = $Language

    # Lists inside lists are flattened. Then through JSON, to get the same types as real answers.
    $own = @{ costs = @($Costs | ForEach-Object { $_ }); loads = @($Loads); replies = @($Replies | ForEach-Object { $_ }) }
    $samples = @(ConvertTo-Json $own -Depth 20 | ConvertFrom-Json)
    if (-not $Alone) { $samples += Get-Content "$PSScriptRoot/../../demo/common.json" -Raw | ConvertFrom-Json }

    $options = @{
        Settings      = $all
        Text          = Import-PowerShellDataFile "$PSScriptRoot/../../text/$Language.psd1"
        Now           = $Now
        PreviousState = $PreviousState
        DemoReplies   = @(New-DemoReply -Samples $samples -Now $Now)
    }
    $context = New-CheckContext @options
    $context.Resources['/included'] = Import-PowerShellDataFile "$PSScriptRoot/../../included-licences.psd1"
    $context.Resources['/decisions'] = @(
        foreach ($line in $Decisions) {
            $copy = @{ State = 'Accepted'; Date = [datetime]'2027-01-04'; ReviewAfter = [datetime]::MinValue; Quantity = 1; Fewer = 0; Before = $null; Saving = $null; Real = $null }
            foreach ($key in $line.Keys) { $copy[$key] = $line[$key] }
            $copy.Id = $copy.Id.ToLowerInvariant()
            [pscustomobject]$copy
        }
    )
    if ($Alone) { $context.Resources['/Resources'] = [pscustomobject]@{ Resources = @{}; Groups = @{} } }
    $context
}

function Invoke-CostCheck {
    <#
    .SYNOPSIS
        Runs one check of this folder and returns its result, without its line in the log.
    #>
    param([Parameter(Mandatory)] [object] $Context, [Parameter(Mandatory)] [string] $Name)
    Invoke-Check -Context $Context -Name $Name -Path "$PSScriptRoot/../../checks/$Name.ps1" 6>$null
}
