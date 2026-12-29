function Test-NoAction {
    <#
    .SYNOPSIS
        Says whether a person decided to do nothing, and whether this decision still applies.
        It ends on its date, or when the quantity becomes larger than what the person saw.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [string] $Id,
        [double] $Quantity = 0
    )

    $decision = Get-Decision -Context $Context -Id $Id
    [bool]($decision -and $decision.State -eq 'NoAction' -and $Context.Now -lt $decision.ReviewAfter -and $Quantity -le $decision.Quantity)
}
