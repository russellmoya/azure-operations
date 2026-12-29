function Invoke-HttpGet {
    <#
    .SYNOPSIS
        The only place in this repository that uses the network. It can only send GET.
    .DESCRIPTION
        Never throws for a network problem: it returns Status 0 and a Problem instead.
        In demo mode it reads sample data and never touches the network.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [uri] $Uri,
        [securestring] $Token,
        [int] $TimeoutSec = 30,
        [int] $MaximumRedirection = 0
    )

    if ($Context.IsDemo) {
        return Get-DemoReply -Context $Context -Uri $Uri
    }

    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    $status = 0
    $content = ''
    $headers = @{}
    $problem = $null
    try {
        if ($Token) {
            $response = Invoke-WebRequest -Method Get -Uri $Uri -Authentication Bearer -Token $Token -TimeoutSec $TimeoutSec -OperationTimeoutSeconds $TimeoutSec -MaximumRedirection $MaximumRedirection -SkipHttpErrorCheck -ErrorAction Stop -Verbose:$false -Debug:$false
        }
        else {
            $response = Invoke-WebRequest -Method Get -Uri $Uri -TimeoutSec $TimeoutSec -OperationTimeoutSeconds $TimeoutSec -MaximumRedirection $MaximumRedirection -SkipHttpErrorCheck -ErrorAction Stop -Verbose:$false -Debug:$false
        }
        $status = [int]$response.StatusCode
        $content = $response.Content
        $headers = $response.Headers
    }
    catch {
        # The message is dropped on purpose: it could hold an address with private values.
        $exception = $_.Exception
        $answer = $exception.PSObject.Properties['Response']
        if ($answer -and $answer.Value) {
            $status = [int]$answer.Value.StatusCode
        }
        elseif ($_.FullyQualifiedErrorId -like 'MaximumRedirectExceeded*') {
            $status = 302
        }
        elseif ($exception -is [System.OperationCanceledException] -or $exception -is [System.TimeoutException]) {
            $problem = 'Timeout'
        }
        else {
            $problem = 'NoAnswer'
        }
    }

    [pscustomobject]@{
        Status     = $status
        Content    = $content
        Headers    = $headers
        DurationMs = [int]$watch.ElapsedMilliseconds
        Problem    = $problem
    }
}
