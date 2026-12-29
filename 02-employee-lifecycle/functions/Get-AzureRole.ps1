function Get-AzureRole {
    <#
    .SYNOPSIS
        Azure roles of a person or a group, in the subscriptions of the settings.
    .DESCRIPTION
        Privileged = can give rights, anywhere, or can change everything in a whole subscription.
        Contributor on one resource group is a normal access: a departure removes it.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [string] $Filter
    )

    foreach ($subscription in $Context.Settings.Subscriptions) {
        $base = "https://management.azure.com/subscriptions/$subscription/providers/Microsoft.Authorization"
        if (-not $Context.Resources.ContainsKey($subscription)) {
            $definitions = @{}
            foreach ($definition in Invoke-ReadOnlyRequest -Context $Context -Service Azure -Uri "$base/roleDefinitions?api-version=2022-04-01" -All) {
                $definitions[(Get-Field $definition 'id' -Required).Split('/')[-1]] = $definition.properties
            }
            $Context.Resources[$subscription] = $definitions
        }

        foreach ($assignment in Invoke-ReadOnlyRequest -Context $Context -Service Azure -Uri "$base/roleAssignments?api-version=2022-04-01&`$filter=$Filter" -All) {
            $role = $Context.Resources[$subscription][(Get-Field $assignment 'properties.roleDefinitionId' -Required).Split('/')[-1]]
            if (-not $role) { Stop-Check -Reason UnexpectedAnswer -Detail 'Azure role' }
            $scope = Get-Field $assignment 'properties.scope' -Required

            $givesRights = $false
            $changesAll = $false
            foreach ($permission in $role.permissions) {
                $giving = 'Microsoft.Authorization/roleAssignments/write'
                $allowed = @($permission.actions | Where-Object { $giving -like $_ })
                $denied = @($permission.notActions | Where-Object { $giving -like $_ })
                if ($allowed -and -not $denied) { $givesRights = $true }
                if ($permission.actions -contains '*') { $changesAll = $true }
            }
            [pscustomobject]@{
                Id           = Get-Field $assignment 'id' -Required
                PrincipalId  = Get-Field $assignment 'properties.principalId' -Required
                Name         = "$($role.roleName), $($scope.Split('/')[-1])"
                IsPrivileged = $givesRights -or ($changesAll -and $scope -notmatch '/resourceGroups/')
            }
        }
    }
}
