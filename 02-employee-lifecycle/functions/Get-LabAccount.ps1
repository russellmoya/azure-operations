function Get-LabAccount {
    <#
    .SYNOPSIS
        Reads accounts from Entra ID, and keeps only the fields that the plan needs.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [string] $Filter
    )

    $fields = 'id,userPrincipalName,employeeId,displayName,accountEnabled,onPremisesSyncEnabled,licenseAssignmentStates,assignedPlans,signInSessionsValidFromDateTime'
    $uri = "https://graph.microsoft.com/v1.0/users?`$filter=$Filter&`$select=$fields"
    foreach ($user in Invoke-ReadOnlyRequest -Context $Context -Service Graph -Uri $uri -All) {
        $plans = @(Get-Field $user 'assignedPlans' | Where-Object { $_ -and (Get-Field $_ 'capabilityStatus') -eq 'Enabled' } | ForEach-Object { Get-Field $_ 'service' })
        [pscustomobject]@{
            Id             = Get-Field $user 'id' -Required
            Login          = Get-Field $user 'userPrincipalName' -Required
            Number         = [string](Get-Field $user 'employeeId')
            Name           = [string](Get-Field $user 'displayName')
            IsOpen         = [bool](Get-Field $user 'accountEnabled' -Required)
            IsSynced       = [bool](Get-Field $user 'onPremisesSyncEnabled')
            HasMailbox     = $plans -contains 'exchange'
            HasFiles       = $plans -contains 'SharePoint'
            SessionsClosed = ConvertTo-UtcDate (Get-Field $user 'signInSessionsValidFromDateTime')
            # Group is empty when the licence was given directly.
            Licences       = @(Get-Field $user 'licenseAssignmentStates' | Where-Object { $_ } | ForEach-Object {
                    [pscustomobject]@{ Sku = $_.skuId; Group = [string]$_.assignedByGroup; State = $_.state }
                })
        }
    }
}
