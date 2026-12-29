function Get-AccountChange {
    <#
    .SYNOPSIS
        Reads the changes that matter for each user: sign-in method, password, role and consent.
    .DESCRIPTION
        Two requests per user. An administrator changes a user, who is then the target. A user who
        gives consent to an app is the author, and the app is the target.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [string[]] $Users
    )

    $since = $Context.Now.AddDays(-30).ToString('yyyy-MM-ddTHH:mm:ssZ', [cultureinfo]::InvariantCulture)
    foreach ($user in $Users) {
        $changes = @(
            foreach ($side in 'target', 'author') {
                $who = if ($side -eq 'target') { "targetResources/any(t:t/id eq '$user')" } else { "initiatedBy/user/id eq '$user'" }
                foreach ($entry in Invoke-ReadOnlyRequest -Context $Context -Service Graph -Uri "https://graph.microsoft.com/v1.0/auditLogs/directoryAudits?`$filter=activityDateTime ge $since and $who" -All) {
                    $activity = [string](Get-Field $entry 'activityDisplayName' -Required)
                    if ((Get-Field $entry 'result') -eq 'failure' -or $activity -match 'requested|canceled|denied') { continue }
                    $rule = @($Context.Settings.Rules.Changes | Where-Object { $activity -like $_.Like })
                    if (-not $rule) { continue }
                    # What an administrator does to other people is not a change of their own account.
                    if ($side -eq 'author' -and $rule[0].Kind -ne 'Consent') { continue }
                    [pscustomobject]@{ Kind = $rule[0].Kind; Date = ConvertTo-UtcDate (Get-Field $entry 'activityDateTime' -Required) }
                }
            }
        )
        [pscustomobject]@{ User = $user; Entries = $changes }
    }
}
