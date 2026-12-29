function Invoke-DemoChange {
    <#
    .SYNOPSIS
        Demo and tests only. Applies a change to the invented tenant, and refuses what the real one refuses.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [string] $Method,
        [Parameter(Mandatory)] [uri] $Uri,
        [AllowNull()] [hashtable] $Body
    )

    $tenant = $Context.Tenant
    $request = "$Method $($Uri.AbsoluteUri)"
    if ($tenant.refuse | Where-Object { $request -like $_ }) { Stop-Check -Reason AccessDenied -Detail 'HTTP 403' }

    $user = $tenant.users | Where-Object { $request -match $_.id } | Select-Object -First 1
    $group = $tenant.groups | Where-Object { $request -match "/groups/$($_.id)/" } | Select-Object -First 1
    if ($group -and $group.groupTypes -contains 'DynamicMembership') { Stop-Check -Reason ServiceError -Detail 'HTTP 400' }
    $answer = $null

    switch -Regex ($request) {
        '^Post .*/v1\.0/users$' {
            if ($Body.userPrincipalName -in $tenant.users.login) { Stop-Check -Reason ServiceError -Detail 'HTTP 400' }
            $answer = [pscustomobject]@{ id = "b0000000-0000-4000-8000-0000$($Body.employeeId.Substring(1).PadLeft(8, '0'))" }
            $tenant.users += [pscustomobject]@{
                id = $answer.id; number = $Body.employeeId; login = $Body.userPrincipalName; name = $Body.displayName; open = $Body.accountEnabled
                synced = $null; sessionsClosed = $Context.Now; groups = @(); passes = @(); licences = @()
            }
            break
        }
        '^Patch .*/v1\.0/users/[0-9a-f-]+$' { $user.open = $Body.accountEnabled; break }
        '/revokeSignInSessions$' { $user.sessionsClosed = $Context.Now; $answer = [pscustomobject]@{ value = $true }; break }
        '^Post .*/members/\$ref$' {
            $member = $tenant.users | Where-Object { $Body['@odata.id'] -like "*$($_.id)" }
            $member.groups = @($member.groups) + $group.displayName
            break
        }
        '^Delete .*/members/[0-9a-f-]+/\$ref$' { $user.groups = @($user.groups | Where-Object { $_ -ne $group.displayName }); break }
        # The real Graph does this too when "/$ref" is missing.
        '^Delete .*/members/[0-9a-f-]+$' { $tenant.users = @($tenant.users | Where-Object { $_ -ne $user }); break }
        '^Post .*/temporaryAccessPassMethods$' {
            $answer = [pscustomobject]@{ id = [string][guid]::NewGuid(); temporaryAccessPass = [string][guid]::NewGuid() }
            $user.passes = @([pscustomobject]@{ id = $answer.id })
            break
        }
        '^Delete .*/temporaryAccessPassMethods/' { $user.passes = @(); break }
        '/assignLicense$' {
            if (-not $user.licences) { Stop-Check -Reason ServiceError -Detail 'HTTP 400' }
            $user.licences = @($user.licences | Where-Object { $_ -notin $Body.removeLicenses })
            break
        }
        '^Delete https://management\.azure\.com/' { $tenant.azureRoles = @($tenant.azureRoles | Where-Object { $_.id -ne $Uri.AbsolutePath }); break }
        '^Put .*\.vault\.azure\.net/secrets/' { $tenant.vault = @($tenant.vault) + $Uri.Segments[-1]; break }
        default { throw "No sample answer for $Method" }
    }
    $Context.Sent.Add("$Method $($Uri.AbsolutePath)")
    Update-DemoReply -Context $Context
    $answer
}
