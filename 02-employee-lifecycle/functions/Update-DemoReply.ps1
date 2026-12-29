function Update-DemoReply {
    <#
    .SYNOPSIS
        Demo and tests only. Turns the invented tenant into the answers that Microsoft Graph and Azure would give.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)] [object] $Context)

    $tenant = $Context.Tenant
    $graph = 'https://graph.microsoft.com/v1.0'
    $answers = [ordered]@{}
    $answers["$graph/organization*"] = @{ verifiedDomains = @(@{ name = $tenant.domain }) }
    $answers["$graph/subscribedSkus*"] = @{ servicePlans = @(@{ servicePlanName = 'EXCHANGE_S_STANDARD' }, @{ servicePlanName = 'AAD_PREMIUM_P2' }) }
    $answers["$graph/roleManagement/directory/roleAssignments*"] = $tenant.roles
    $answers["$graph/roleManagement/directory/roleEligibilityScheduleInstances*"] = $tenant.eligibleRoles
    $answers["$graph/groups[?]*"] = $tenant.groups
    $answers["$graph/devices*"] = $tenant.devices
    $answers['*/roleDefinitions*'] = $tenant.roleDefinitions

    $users = foreach ($user in $tenant.users) {
        $own = @($tenant.groups | Where-Object { $_.displayName -in $user.groups })
        $ownIds = @($own | ForEach-Object { $_.id })
        $licences = @($own | Where-Object { $_.licence } | ForEach-Object { @{ skuId = $_.licence; assignedByGroup = $_.id; state = $tenant.licenceState } })
        $licences += @($user.licences | ForEach-Object { @{ skuId = $_; assignedByGroup = $null; state = 'Active' } })
        $answer = @{
            id                              = $user.id
            userPrincipalName               = $user.login
            employeeId                      = $user.number
            displayName                     = $user.name
            accountEnabled                  = $user.open
            onPremisesSyncEnabled           = $user.synced
            signInSessionsValidFromDateTime = $user.sessionsClosed
            licenseAssignmentStates         = $licences
            assignedPlans                   = @(if ($licences) { foreach ($service in 'exchange', 'SharePoint') { @{ service = $service; capabilityStatus = 'Enabled' } } })
        }
        $answers["$graph/users/$($user.id)/memberOf*"] = @($own | ForEach-Object { $_ | Select-Object *, @{ Name = '@odata.type'; Expression = { '#microsoft.graph.group' } } })
        $answers["$graph/users/$($user.id)/authentication/temporaryAccessPassMethods*"] = $user.passes
        $answers["*assignedTo('$($user.id)')*"] = @($tenant.azureRoles | Where-Object { $_.properties.principalId -eq $user.id -or $_.properties.principalId -in $ownIds })
        $answers["*startswith(userPrincipalName,'$($user.login.Split('@')[0])@')*"] = $answer
        $answers["*employeeId*'$($user.number)'*"] = @($answers["*employeeId*'$($user.number)'*"] | Where-Object { $_ }) + $answer
        # Graph finds only names that start with "lab-".
        if ($user.login -like 'lab-*') { $answer }
    }
    $answers["*startswith(userPrincipalName,'lab-')*"] = $users
    $answers["*employeeId%20eq*"] = @()
    foreach ($group in $tenant.groups) {
        $answers["$graph/groups/$($group.id)/members*"] = @($tenant.users | Where-Object { $group.displayName -in $_.groups } | ForEach-Object { @{ id = $_.id } })
        $answers["*principalId*'$($group.id)'*"] = @($tenant.azureRoles | Where-Object { $_.properties.principalId -eq $group.id })
    }

    $Context.DemoReplies = @(
        foreach ($url in $answers.Keys) {
            [pscustomobject]@{ url = $url; replies = @([pscustomobject]@{ status = 200; body = @{ value = @($answers[$url] | Where-Object { $null -ne $_ }) } }) }
        }
    )
}
