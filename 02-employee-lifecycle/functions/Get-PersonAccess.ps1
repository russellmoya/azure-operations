function Get-PersonAccess {
    <#
    .SYNOPSIS
        Reads the groups and the roles of one person, and says if this person is an administrator.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [string] $Id
    )

    $memberships = @(Invoke-ReadOnlyRequest -Context $Context -Service Graph -Uri "https://graph.microsoft.com/v1.0/users/$Id/memberOf" -All)
    $groups = @(
        foreach ($entry in $memberships | Where-Object { $_.'@odata.type' -eq '#microsoft.graph.group' }) {
            [pscustomobject]@{
                Id        = Get-Field $entry 'id' -Required
                # Graph leaves this field empty when the permission is missing.
                Name      = Get-Field $entry 'displayName' -Required
                Kind      = Get-GroupKind $entry
                HoldsRole = [bool](Get-Field $entry 'isAssignableToRole')
            }
        }
    )
    $azureRoles = @(Get-AzureRole -Context $Context -Filter "assignedTo('$Id')")
    $holders = Get-RoleHolder -Context $Context
    $isAdministrator = @($memberships | Where-Object { $_.'@odata.type' -eq '#microsoft.graph.directoryRole' }).Count -gt 0 -or
        @($groups | Where-Object { $_.HoldsRole -or $_.Id -in $holders }).Count -gt 0 -or
        $Id -in $holders -or
        @($azureRoles | Where-Object IsPrivileged).Count -gt 0

    [pscustomobject]@{
        Groups          = $groups
        AzureRoles      = $azureRoles
        IsAdministrator = $isAdministrator
    }
}
