function Invoke-ReadOnlyRequest {
    <#
    .SYNOPSIS
        Reads from a Microsoft API. Anything other than a complete, valid answer stops the check.
    .PARAMETER All
        Reads every page and returns the entries of the "value" list.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [ValidateSet('Azure', 'KeyVault', 'Graph', 'AzureDevOps')] [string] $Service,
        [Parameter(Mandatory)] [uri] $Uri,
        [switch] $All,
        [int] $MaxPages = 200,
        [int] $MaxTries = 3
    )

    $allowedHosts = @{
        Azure       = '^management\.azure\.com$'
        KeyVault    = '^[a-z0-9-]+\.vault\.azure\.net$'
        Graph       = '^graph\.microsoft\.com$'
        AzureDevOps = '^(dev\.azure\.com|[a-z0-9-]+\.visualstudio\.com)$'
    }

    $next = $Uri
    $page = 0
    while ($next) {
        $page++
        if ($page -gt $MaxPages) { Stop-Check -Reason UnexpectedAnswer -Detail "more than $MaxPages pages" }

        # A token must never leave for another address, even if an answer asks for it.
        if ($next.Scheme -ne 'https' -or $next.Host -notmatch $allowedHosts[$Service]) {
            Stop-Check -Reason UnexpectedAnswer -Detail 'address not allowed'
        }
        if (-not $Context.IsDemo -and -not $Context.Tokens.ContainsKey($Service)) {
            Stop-Check -Reason SignIn -Detail $Service
        }

        # A service that already did not answer gets one try only. Otherwise a large outage
        # would use all the time of the run, and there would be no report at all.
        $tries = if ($Context.SilentHosts -contains $next.Host) { 1 } else { $MaxTries }
        $try = 0
        do {
            $try++
            $reply = Invoke-HttpGet -Context $Context -Uri $next -Token $Context.Tokens[$Service]
            $again = $try -lt $tries -and ($reply.Problem -or $reply.Status -eq 429 -or $reply.Status -ge 500)
            if ($again -and -not $Context.IsDemo) {
                $wait = 5 * $try
                $asked = 0
                if ($reply.Headers['Retry-After'] -and [int]::TryParse([string]@($reply.Headers['Retry-After'])[0], [ref]$asked)) {
                    $wait = [Math]::Min([Math]::Max($asked, 1), 60)
                }
                Start-Sleep -Seconds $wait
            }
        } while ($again)

        $detail = "HTTP $($reply.Status), $($next.Host)"
        if ($reply.Problem) {
            $Context.SilentHosts.Add($next.Host)
            Stop-Check -Reason $reply.Problem -Detail $next.Host
        }
        switch ($reply.Status) {
            200 { break }
            # Azure DevOps answers 203 or 302 (its sign-in page) when access is refused.
            { $_ -in 203, 302, 401, 403 } { Stop-Check -Reason AccessDenied -Detail $detail }
            404 { Stop-Check -Reason NotFound -Detail $detail }
            { $_ -eq 429 -or $_ -ge 500 } { Stop-Check -Reason ServiceError -Detail $detail }
            default { Stop-Check -Reason UnexpectedAnswer -Detail $detail }
        }

        $json = $null
        try { $json = ConvertFrom-Json $reply.Content -Depth 50 }
        catch { Stop-Check -Reason UnexpectedAnswer -Detail "not JSON, $($next.Host)" }
        if ($null -eq $json) { Stop-Check -Reason UnexpectedAnswer -Detail "empty, $($next.Host)" }

        if (-not $All) { return $json }

        if (-not $json.PSObject.Properties['value']) {
            Stop-Check -Reason UnexpectedAnswer -Detail "no list, $($next.Host)"
        }
        $json.value

        $link = $json.PSObject.Properties['nextLink'] ?? $json.PSObject.Properties['@odata.nextLink']
        $continuation = $reply.Headers['x-ms-continuationtoken']
        if ($link -and $link.Value) {
            $next = [uri]$link.Value
        }
        elseif ($Service -eq 'AzureDevOps' -and $continuation) {
            $separator = if ($Uri.Query) { '&' } else { '?' }
            $next = [uri]($Uri.AbsoluteUri + $separator + 'continuationToken=' + [uri]::EscapeDataString([string]@($continuation)[0]))
        }
        else {
            $next = $null
        }
    }
}
