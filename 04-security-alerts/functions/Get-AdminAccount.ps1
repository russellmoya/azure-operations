function Get-AdminAccount {
    <#
    .SYNOPSIS
        Returns the numbers of the accounts that hold, or can activate, an Entra administrator role.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [ValidateSet('roleAssignments', 'roleEligibilitySchedules')] [string] $List
    )

    $entries = @(Invoke-ReadOnlyRequest -Context $Context -Service Graph -Uri "https://graph.microsoft.com/v1.0/roleManagement/directory/${List}?`$expand=principal" -All)
    # Every organisation has an administrator. None at all means that we do not see them.
    if (-not $entries -and $List -eq 'roleAssignments') { Stop-Check -Reason NothingVisible }

    $groups = @(
        foreach ($entry in $entries) {
            $id = Get-Field $entry 'principalId' -Required
            $id
            if ((Get-ODataType (Get-Field $entry 'principal')) -eq 'group') { "group:$id" }
        }
    )
    $groups | Where-Object { $_ -notlike 'group:*' } | Sort-Object -Unique
    foreach ($group in $groups | Where-Object { $_ -like 'group:*' } | Sort-Object -Unique) {
        $id = $group.Substring(6)
        if (-not (Test-Identifier $id)) { Stop-Check -Reason UnexpectedAnswer -Detail 'principalId' }
        Invoke-ReadOnlyRequest -Context $Context -Service Graph -Uri "https://graph.microsoft.com/v1.0/groups/$id/transitiveMembers" -All |
            ForEach-Object { Get-Field $_ 'id' -Required }
    }
}
