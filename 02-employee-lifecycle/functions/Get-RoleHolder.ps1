function Get-RoleHolder {
    <#
    .SYNOPSIS
        Ids of the people and groups that hold an Entra role, active or eligible. Read once per run.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)] [object] $Context)

    if (-not $Context.Resources.ContainsKey('RoleHolders')) {
        $base = 'https://graph.microsoft.com/v1.0'
        $holders = @(Invoke-ReadOnlyRequest -Context $Context -Service Graph -Uri "$base/roleManagement/directory/roleAssignments" -All)
        # Every tenant has an administrator. An empty list means "no access", not "no administrator".
        if (-not $holders) { Stop-Check -Reason NothingVisible -Detail 'Entra roles' }

        # Eligible roles exist only with Entra ID P2 or Governance. Without them, this question is refused.
        $plans = @(Invoke-ReadOnlyRequest -Context $Context -Service Graph -Uri "$base/subscribedSkus" -All | ForEach-Object { $_.servicePlans } | ForEach-Object { $_.servicePlanName })
        if ($plans -match 'AAD_PREMIUM_P2|GOVERNANCE') {
            $holders += @(Invoke-ReadOnlyRequest -Context $Context -Service Graph -Uri "$base/roleManagement/directory/roleEligibilityScheduleInstances" -All)
        }
        $Context.Resources['RoleHolders'] = @($holders | ForEach-Object { Get-Field $_ 'principalId' -Required } | Sort-Object -Unique)
    }
    $Context.Resources['RoleHolders']
}
