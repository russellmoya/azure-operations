function Invoke-ChangeRequest {
    <#
    .SYNOPSIS
        Sends one change. The only function here that sends something else than GET. Only Send-Change may call it.
    .PARAMETER Patient
        The account was just created: "not found" means "not yet".
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [ValidateSet('Azure', 'KeyVault', 'Graph')] [string] $Service,
        [Parameter(Mandatory)] [ValidateSet('Post', 'Patch', 'Put', 'Delete')] [string] $Method,
        [Parameter(Mandatory)] [uri] $Uri,
        [hashtable] $Body,
        [switch] $Patient
    )

    if ($Context.IsDemo) { return Invoke-DemoChange -Context $Context -Method $Method -Uri $Uri -Body $Body }
    if (-not $Context.Tokens.ContainsKey($Service)) { Stop-Check -Reason SignIn -Detail $Service }

    $request = @{
        Method             = $Method
        Uri                = $Uri
        Authentication     = 'Bearer'
        Token              = $Context.Tokens[$Service]
        ContentType        = 'application/json'
        TimeoutSec         = 30
        MaximumRedirection = 0
        SkipHttpErrorCheck = $true
        ErrorAction        = 'Stop'
        # The body can hold a password: never show it.
        Verbose            = $false
        Debug              = $false
    }
    if ($Body) { $request.Body = [System.Text.Encoding]::UTF8.GetBytes((ConvertTo-Json $Body -Depth 5)) }

    for ($try = 1; $true; $try++) {
        try { $response = Invoke-WebRequest @request }
        # The message is dropped on purpose: it could hold private values.
        catch { Stop-Check -Reason NoAnswer -Detail $Uri.Host }

        $status = [int]$response.StatusCode
        if ($status -ge 200 -and $status -lt 300) {
            $Context.Sent.Add("$Method $($Uri.AbsolutePath)")
            if ($response.Content -is [string] -and $response.Content) { return ConvertFrom-Json $response.Content }
            return
        }
        # Already gone: this is what we wanted.
        if ($Method -eq 'Delete' -and $status -eq 404) { return }

        $again = $status -eq 429 -or $status -ge 500 -or ($Patient -and $status -in 400, 404)
        if (-not $again -or $try -ge 5) {
            $reason = switch ($status) { { $_ -in 401, 403 } { 'AccessDenied' } 404 { 'NotFound' } default { 'ServiceError' } }
            Stop-Check -Reason $reason -Detail "HTTP $status, $($Uri.Host)"
        }
        Start-Sleep -Seconds (5 * $try)
    }
}
