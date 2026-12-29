function Send-Change {
    <#
    .SYNOPSIS
        The only door for a change. It receives a step and a checked person, never an address or a body.
    .DESCRIPTION
        It checks the safety rules again, just before each request, then builds the request itself.
        Something that is not in this list cannot happen: there is no way to delete an account,
        to open a blocked one, or to add a licence.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [object] $Person,
        [Parameter(Mandatory)] [object] $Step
    )

    $settings = $Context.Settings
    $graph = 'https://graph.microsoft.com/v1.0'
    $isNew = $Step.Name -eq 'CreateAccount'
    $id = [string](Get-Field $Person 'Account.Id')
    $name = "$((Get-SafetyRule).Prefix)$($Person.Number)"
    $login = "$name@$($settings.Domain)"
    $guid = '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$'
    $groups = if ($Person.Access) { @($Person.Access.Groups | Where-Object Kind -EQ 'Direct' | ForEach-Object Id) } else { @() }

    $refused = if ($Context.CanChange -isnot [bool] -or -not $Context.CanChange) { 'CanChange' }
    elseif ($Context.EligibleUnknown -or $Person.IsAdministrator -isnot [bool] -or $Person.IsAdministrator) { 'Administrator' }
    elseif (-not $isNew -and ($id -notmatch $guid -or $Person.Account.Login -ne $login)) { 'Account' }
    elseif ($Step.Name -eq 'AddGroup' -and $Step.Target -notin $Context.Resources['GroupIds']) { 'Group' }
    elseif ($Step.Name -in 'RemoveGroup', 'RemoveLicenceGroup' -and $Step.Target -notin $groups) { 'Group' }
    elseif ($Step.Name -eq 'RemoveAzureRole' -and -not ($Person.Access.AzureRoles | Where-Object { $_.Id -eq $Step.Target -and $_.PrincipalId -eq $id })) { 'Azure role' }
    if ($refused) { Stop-Lifecycle -Reason Door -Detail $refused }

    $user = "$graph/users/$id"
    switch ($Step.Name) {
        'CreateAccount' {
            $body = @{
                accountEnabled    = $true
                displayName       = $Person.Employee.Name
                givenName         = $Person.Employee.FirstName
                surname           = $Person.Employee.LastName
                mailNickname      = $name
                userPrincipalName = $login
                employeeId        = $Person.Number
                usageLocation     = $settings.UsageLocation
                # Nobody knows this password: it exists only in this request. The first sign-in uses the pass.
                passwordProfile   = @{
                    password                      = [System.Convert]::ToBase64String([System.Security.Cryptography.RandomNumberGenerator]::GetBytes(48))
                    forceChangePasswordNextSignIn = $false
                }
            }
            $answer = Invoke-ChangeRequest -Context $Context -Service Graph -Method Post -Uri "$graph/users" -Body $body
            $Person.Account = [pscustomobject]@{ Id = Get-Field $answer 'id' -Required; Login = $login; IsNew = $true }
        }
        'AddGroup' {
            $body = @{ '@odata.id' = "$graph/directoryObjects/$id" }
            # Entra ID needs a moment before a new account can join a group.
            $null = Invoke-ChangeRequest -Context $Context -Service Graph -Method Post -Uri "$graph/groups/$($Step.Target)/members/`$ref" -Body $body -Patient:([bool](Get-Field $Person 'Account.IsNew'))
        }
        'CreatePass' {
            $start = ConvertTo-UtcTime -Context $Context -Day $Person.Employee.FirstDay -Time $settings.PassStart
            $body = @{ lifetimeInMinutes = $settings.PassMinutes; isUsableOnce = $true }
            if ($start -gt $Context.Now) { $body.startDateTime = $start.ToString('yyyy-MM-ddTHH:mm:ssZ') } else { $start = $Context.Now }
            $pass = Invoke-ChangeRequest -Context $Context -Service Graph -Method Post -Uri "$user/authentication/temporaryAccessPassMethods" -Body $body -Patient:([bool](Get-Field $Person 'Account.IsNew'))
            try {
                $ends = [System.DateTimeOffset]::new($start.AddMinutes($settings.PassMinutes)).ToUnixTimeSeconds()
                $body = @{ value = Get-Field $pass 'temporaryAccessPass' -Required; attributes = @{ exp = $ends } }
                $null = Invoke-ChangeRequest -Context $Context -Service KeyVault -Method Put -Uri "https://$($settings.PassVault).vault.azure.net/secrets/pass-$($Person.Number)?api-version=7.4" -Body $body
            }
            catch {
                # Nobody could read this pass. Without it, the next run makes a new one.
                $null = Invoke-ChangeRequest -Context $Context -Service Graph -Method Delete -Uri "$user/authentication/temporaryAccessPassMethods/$(Get-Field $pass 'id' -Required)"
                throw
            }
        }
        'BlockSignIn' {
            $null = Invoke-ChangeRequest -Context $Context -Service Graph -Method Patch -Uri $user -Body @{ accountEnabled = $false }
        }
        'RevokeSessions' {
            $answer = Invoke-ChangeRequest -Context $Context -Service Graph -Method Post -Uri "$user/revokeSignInSessions"
            if ((Get-Field $answer 'value') -ne $true) { Stop-Check -Reason UnexpectedAnswer -Detail 'revokeSignInSessions' }
        }
        'RemoveAzureRole' {
            $null = Invoke-ChangeRequest -Context $Context -Service Azure -Method Delete -Uri "https://management.azure.com$($Step.Target)?api-version=2022-04-01"
        }
        { $_ -in 'RemoveGroup', 'RemoveLicenceGroup' } {
            if ($Person.Kind -eq 'RoleChange' -and $Step.Name -eq 'RemoveLicenceGroup') { Wait-Licence -Context $Context -Person $Person }
            # Without "/$ref" at the end, Graph deletes the person.
            $null = Invoke-ChangeRequest -Context $Context -Service Graph -Method Delete -Uri "$graph/groups/$($Step.Target)/members/$id/`$ref"
        }
        'RemoveLicence' {
            $null = Invoke-ChangeRequest -Context $Context -Service Graph -Method Post -Uri "$user/assignLicense" -Body @{ addLicenses = @(); removeLicenses = @($Step.Target) }
        }
        default { Stop-Lifecycle -Reason Door -Detail $Step.Name }
    }
}
