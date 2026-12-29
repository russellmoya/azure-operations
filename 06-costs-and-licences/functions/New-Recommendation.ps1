function New-Recommendation {
    <#
    .SYNOPSIS
        Builds a recommendation, or a question: saving, risk, effort, proof and steps by hand.
    .PARAMETER Text
        Name of the texts: What, Impact (what could go wrong), Action, Proof, and Step1, Step2...
    .PARAMETER Saving
        Amount per month. 0 = no direct saving. Empty = not known, and Reason names the text that says why.
    .PARAMETER Fewer
        For licences: how many can be given back. Used later to measure the real saving.
    .PARAMETER Target
        What is saved. The total counts each target once.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [string] $Check,
        [Parameter(Mandatory)] [string] $Id,
        [Parameter(Mandatory)] [string] $Text,
        [object[]] $Values = @(),
        [Parameter(Mandatory)] [ValidateSet('Low', 'Medium', 'High')] [string] $Risk,
        [Parameter(Mandatory)] [ValidateSet('Low', 'Medium', 'High')] [string] $Effort,
        [AllowNull()] [object] $Saving,
        [string] $Currency,
        [string] $Reason,
        [object[]] $ReasonValues = @(),
        [int] $Quantity = 1,
        [int] $Fewer,
        [AllowNull()] [object] $Before,
        [string] $Target,
        [string] $Link,
        [switch] $Question
    )

    $Id = Get-SafeId $Id
    $kind = if (Test-NoAction -Context $Context -Id $Id -Quantity $Quantity) { 'NoAction' } elseif ($Question) { 'Question' } else { 'Recommendation' }
    $level = if ($kind -eq 'Recommendation') { 'Attention' } else { 'Information' }
    $item = New-ReportItem -Context $Context -Check $Check -Level $level -Id $Id -Text $Text -Values $Values -Link $Link

    $safe = @($Values | ForEach-Object { Protect-Text $_ })
    Add-ItemField -Item $item -Fields @{
        Kind       = $kind
        Proof      = Get-Text -Context $Context -Key "$Text.Proof" -Values $safe
        Steps      = @(foreach ($number in 1..9) { if ($Context.Text.ContainsKey("$Text.Step$number")) { Get-Text -Context $Context -Key "$Text.Step$number" -Values $safe } })
        Risk       = $Risk
        Effort     = $Effort
        Saving     = $Saving
        SavingText = if ($null -eq $Saving) { Get-Text -Context $Context -Key $Reason -Values @($ReasonValues | ForEach-Object { Protect-Text $_ }) }
        elseif ($Saving -eq 0) { Get-Text -Context $Context -Key 'Saving.None' }
        else { Format-Money -Context $Context -Amount $Saving -Currency $Currency }
        Currency   = $Currency
        Quantity   = $Quantity
        Fewer      = $Fewer
        Before     = $Before
        Target     = if ($Target) { $Target.ToLowerInvariant() } else { $item.Id }
    }
}
