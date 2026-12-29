function Get-GroupKind {
    <#
    .SYNOPSIS
        Says who can change the members of a group: Direct (this tool), Dynamic (its own rule) or ByHand (Graph refuses).
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [object] $Group)

    $types = @(Get-Field $Group 'groupTypes')
    if ($types -contains 'DynamicMembership') { return 'Dynamic' }
    if ((Get-Field $Group 'onPremisesSyncEnabled') -or ((Get-Field $Group 'mailEnabled') -and $types -notcontains 'Unified')) { return 'ByHand' }
    'Direct'
}
