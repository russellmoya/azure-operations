function New-PlanStep {
    <#
    .SYNOPSIS
        One step of a plan. Its key names the person, the account, the step and the target: this is what gets approved.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Person,
        [Parameter(Mandatory)] [string] $Name,
        [string] $Target = '',
        [object[]] $Values = @()
    )

    $isChange = $Name -notlike 'List*'
    [pscustomobject]@{
        Name     = $Name
        Target   = $Target
        Values   = $Values
        Key      = '{0}|{1}|{2}|{3}' -f $Person.Number, (Get-Field $Person 'Account.Id'), $Name, $Target
        IsChange = $isChange
        State    = if ($isChange) { 'Planned' } else { 'Listed' }
        Problem  = ''
    }
}
