BeforeAll {
    Import-Module "$PSScriptRoot/../Shared.psd1"
    . "$PSScriptRoot/helpers/New-TestContext.ps1"

    function Get-Reason([scriptblock] $Script) {
        try { $null = & $Script; 'none' } catch { $_.Exception.Data['Reason'] }
    }
    $url = 'https://management.azure.com/things?api-version=1'
}

Describe 'Invoke-ReadOnlyRequest' {
    It 'turns HTTP <Status> into <Reason>' -ForEach @(
        @{ Status = 401; Reason = 'AccessDenied' }
        @{ Status = 403; Reason = 'AccessDenied' }
        @{ Status = 302; Reason = 'AccessDenied' }
        @{ Status = 203; Reason = 'AccessDenied' }
        @{ Status = 404; Reason = 'NotFound' }
        @{ Status = 429; Reason = 'ServiceError' }
        @{ Status = 503; Reason = 'ServiceError' }
        @{ Status = 400; Reason = 'UnexpectedAnswer' }
    ) {
        $context = New-TestContext -Replies @{ url = '*'; replies = @(@{ status = $Status; body = @{} }) }
        Get-Reason { Invoke-ReadOnlyRequest -Context $context -Service Azure -Uri $url } | Should -Be $Reason
    }

    It 'stops when the answer is <Case>' -ForEach @(
        @{ Case = 'a time-out'; Reply = @{ status = 0; problem = 'Timeout' }; Reason = 'Timeout' }
        @{ Case = 'a web page'; Reply = @{ status = 200; body = '<html>sign in</html>' }; Reason = 'UnexpectedAnswer' }
        @{ Case = 'empty'; Reply = @{ status = 200; body = '' }; Reason = 'UnexpectedAnswer' }
        @{ Case = 'without a list'; Reply = @{ status = 200; body = @{ other = 1 } }; Reason = 'UnexpectedAnswer' }
    ) {
        $context = New-TestContext -Replies @{ url = '*'; replies = @($Reply) }
        Get-Reason { Invoke-ReadOnlyRequest -Context $context -Service Azure -Uri $url -All } | Should -Be $Reason
    }

    It 'tries again after a passing error' {
        $context = New-TestContext -Replies @{ url = '*'; replies = @(@{ status = 503 }, @{ status = 200; body = @{ value = @(@{ name = 'a' }) } }) }
        (Invoke-ReadOnlyRequest -Context $context -Service Azure -Uri $url -All).name | Should -Be 'a'
    }

    It 'reads every page of <Service>' -ForEach @(
        @{ Service = 'Azure'; First = 'https://management.azure.com/x'; Second = 'https://management.azure.com/x?page=2'; Field = 'nextLink' }
        @{ Service = 'Graph'; First = 'https://graph.microsoft.com/x'; Second = 'https://graph.microsoft.com/x?page=2'; Field = '@odata.nextLink' }
    ) {
        $context = New-TestContext -Replies @(
            @{ url = $Second; replies = @(@{ status = 200; body = @{ value = @(@{ name = 'b' }) } }) }
            @{ url = $First; replies = @(@{ status = 200; body = @{ value = @(@{ name = 'a' }); $Field = $Second } }) }
        )
        (Invoke-ReadOnlyRequest -Context $context -Service $Service -Uri $First -All).name | Should -Be 'a', 'b'
    }

    It 'reads every page of Azure DevOps' {
        $context = New-TestContext -Replies @(
            @{ url = '*continuationToken=t%2F2'; replies = @(@{ status = 200; body = @{ value = @(@{ name = 'b' }) } }) }
            @{ url = '*'; replies = @(@{ status = 200; continuationToken = 't/2'; body = @{ value = @(@{ name = 'a' }) } }) }
        )
        (Invoke-ReadOnlyRequest -Context $context -Service AzureDevOps -Uri 'https://dev.azure.com/o/p/_apis/x?a=1' -All).name | Should -Be 'a', 'b'
    }

    It 'asks a silent service three times, then only once per request' {
        $context = New-TestContext -Replies @{ url = '*'; replies = @(@{ status = 0; problem = 'Timeout' }) }
        $null = Get-Reason { Invoke-ReadOnlyRequest -Context $context -Service Azure -Uri $url }
        $context.DemoCalls['*'] | Should -Be 3
        $null = Get-Reason { Invoke-ReadOnlyRequest -Context $context -Service Azure -Uri $url }
        $context.DemoCalls['*'] | Should -Be 4
    }

    It 'asks only once for a group that cannot be read' {
        $context = New-TestContext -Replies @{ url = '*'; replies = @(@{ status = 403 }) }
        foreach ($i in 1..3) { Get-Reason { Get-GroupResource -Context $context -Group 'rg-test' } | Should -Be 'AccessDenied' }
        $context.DemoCalls['*'] | Should -Be 1
    }

    It 'does not follow endless pages' {
        $context = New-TestContext -Replies @{ url = '*'; replies = @(@{ status = 200; body = @{ value = @(); nextLink = $url } }) }
        Get-Reason { Invoke-ReadOnlyRequest -Context $context -Service Azure -Uri $url -All -MaxPages 3 } | Should -Be 'UnexpectedAnswer'
    }

    It 'never sends a token to <Address>' -ForEach @(
        @{ Address = 'https://evil.example.com/x' }
        @{ Address = 'http://management.azure.com/x' }
        @{ Address = 'https://management.azure.com.evil.example.com/x' }
    ) {
        $context = New-TestContext -Replies @(
            @{ url = $url; replies = @(@{ status = 200; body = @{ value = @(); nextLink = $Address } }) }
            @{ url = '*'; replies = @(@{ status = 200; body = @{ value = @() } }) }
        )
        Get-Reason { Invoke-ReadOnlyRequest -Context $context -Service Azure -Uri $url -All } | Should -Be 'UnexpectedAnswer'
        $context.DemoCalls.Count | Should -Be 1
    }

    It 'says so when sign-in failed' {
        $context = New-TestContext
        $context.IsDemo = $false
        Get-Reason { Invoke-ReadOnlyRequest -Context $context -Service Azure -Uri $url } | Should -Be 'SignIn'
    }
}

Describe 'Initialize-AccessToken' {
    BeforeEach {
        $context = New-TestContext
        $context.IsDemo = $false
        $saved = $env:SYSTEM_ACCESSTOKEN
        $env:SYSTEM_ACCESSTOKEN = $null
    }
    AfterEach { $env:SYSTEM_ACCESSTOKEN = $saved }

    It 'keeps tokens protected and prints none' {
        InModuleScope Shared { function script:az { $global:LASTEXITCODE = 0; 'fake-value' } }
        $env:SYSTEM_ACCESSTOKEN = 'fake-value'
        $log = Initialize-AccessToken -Context $context 6>&1 | Out-String
        $context.Tokens.Count | Should -Be 4
        $context.Tokens.Values | ForEach-Object { $_ | Should -BeOfType securestring }
        $log | Should -Not -Match 'fake-value'
    }

    It 'continues without a token when sign-in fails' {
        InModuleScope Shared { function script:az { $global:LASTEXITCODE = 1; 'someone@example.com is not signed in' } }
        $log = Initialize-AccessToken -Context $context 6>&1 | Out-String
        $context.Tokens.Count | Should -Be 0
        $log | Should -Match 'Sign-in failed'
        $log | Should -Not -Match 'someone'
    }

    AfterAll { InModuleScope Shared { Remove-Item function:az -ErrorAction SilentlyContinue } }
}

Describe 'Invoke-HttpGet, with a web server on this computer' {
    BeforeAll {
        $context = New-TestContext
        $context.IsDemo = $false
        $port = Get-Random -Minimum 20000 -Maximum 40000
        $base = "http://localhost:$port"
        $server = Start-ThreadJob -ScriptBlock {
            $listener = [System.Net.HttpListener]::new()
            $listener.Prefixes.Add("http://localhost:$($using:port)/")
            $listener.Start()
            # Ends by itself after 30 seconds, so a failed test can never block PowerShell.
            $end = [datetime]::UtcNow.AddSeconds(30)
            $waiting = $listener.GetContextAsync()
            while ([datetime]::UtcNow -lt $end) {
                if (-not $waiting.Wait(200)) { continue }
                $call = $waiting.Result
                $path = $call.Request.Url.AbsolutePath
                if ($path -eq '/redirect') { $call.Response.StatusCode = 302; $call.Response.RedirectLocation = '/method' }
                if ($path -eq '/error') { $call.Response.StatusCode = 500 }
                if ($path -eq '/slow') { Start-Sleep -Seconds 2 }
                if ($path -eq '/stall') {
                    # Starts an answer, then goes silent before the end.
                    $call.Response.ContentLength64 = 1000
                    $call.Response.OutputStream.Write([byte[]](65, 65, 65), 0, 3)
                    $call.Response.OutputStream.Flush()
                    Start-Sleep -Seconds 3
                    $call.Response.Abort()
                    $waiting = $listener.GetContextAsync()
                    continue
                }
                try {
                    $bytes = [System.Text.Encoding]::UTF8.GetBytes($call.Request.HttpMethod)
                    $call.Response.ContentType = 'text/plain'
                    $call.Response.OutputStream.Write($bytes, 0, $bytes.Length)
                    $call.Response.Close()
                }
                catch { Write-Verbose 'The caller left.' }
                if ($path -eq '/stop') { break }
                $waiting = $listener.GetContextAsync()
            }
            $listener.Close()
        }
        function Get-Page($Path, $Options = @{}) {
            InModuleScope Shared -Parameters @{ c = $context; u = "$base$Path"; o = $Options } { Invoke-HttpGet -Context $c -Uri $u @o }
        }
        foreach ($wait in 1..50) {
            if ((Get-Page '/method').Status -eq 200) { break }
            Start-Sleep -Milliseconds 100
        }
    }
    AfterAll {
        $null = Get-Page '/stop' @{ TimeoutSec = 2 }
        $server | Wait-Job -Timeout 35 | Remove-Job -Force
    }

    It 'sends GET' { (Get-Page '/method').Content | Should -Be 'GET' }
    It 'returns an error status without throwing' { (Get-Page '/error').Status | Should -Be 500 }
    It 'does not follow a redirect by default' { (Get-Page '/redirect').Status | Should -Be 302 }
    It 'follows a redirect when asked' { (Get-Page '/redirect' @{ MaximumRedirection = 5 }).Status | Should -Be 200 }
    It 'reports a time-out' { (Get-Page '/slow' @{ TimeoutSec = 1 }).Problem | Should -Be 'Timeout' }
    It 'does not wait for an answer that stops halfway' {
        $watch = [System.Diagnostics.Stopwatch]::StartNew()
        (Get-Page '/stall' @{ TimeoutSec = 1 }).Problem | Should -Be 'Timeout'
        $watch.Elapsed.TotalSeconds | Should -BeLessThan 2.5
    }
    It 'accepts a header that is missing, even in strict mode' {
        Set-StrictMode -Version Latest
        (Get-Page '/method').Headers['x-ms-continuationtoken'] | Should -BeNullOrEmpty
    }
    It 'reports an address that does not answer' {
        $reply = InModuleScope Shared -Parameters @{ c = $context } { Invoke-HttpGet -Context $c -Uri 'http://localhost:1/' -TimeoutSec 5 }
        $reply.Problem | Should -Not -BeNullOrEmpty
        $reply.Status | Should -Be 0
    }
}
