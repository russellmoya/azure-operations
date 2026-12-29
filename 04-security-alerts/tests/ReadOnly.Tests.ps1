# Proves that this folder, and the shared functions it uses, cannot change anything.
BeforeDiscovery {
    $root = (Resolve-Path "$PSScriptRoot/../..").ProviderPath
    $scripts = foreach ($folder in '04-security-alerts', 'shared') {
        Get-ChildItem (Join-Path $root $folder) -Recurse -Include *.ps1, *.psm1 | ForEach-Object {
            @{ Path = $_.FullName; Short = [System.IO.Path]::GetRelativePath($root, $_.FullName).Replace('\', '/') }
        }
    }
    $product = $scripts | Where-Object { $_.Short -notmatch '/tests/' }
    $tests = $scripts | Where-Object { $_.Short -match '/tests/' }
    $queries = Get-ChildItem "$PSScriptRoot/../queries/*.kql" | ForEach-Object { @{ Path = $_.FullName; Name = $_.Name } }
}

BeforeAll {
    . "$PSScriptRoot/../../shared/tests/helpers/Find-UnsafeCommand.ps1"
    $known = Get-ChildItem "$PSScriptRoot/../../shared/Public", "$PSScriptRoot/../../shared/Private", "$PSScriptRoot/../functions" -Filter *.ps1 | ForEach-Object BaseName

    function Find-Problem($Path, $Extra = '') {
        $name = Split-Path $Path -Leaf
        # The one line that may load a file, word for word, in the loader only. The same as in the shared module.
        $accepted = if ($name -eq 'SecurityAlerts.psm1') { 'runs a command chosen at run time: . $file.FullName' }
        Find-UnsafeCommand -Code ((Get-Content $Path -Raw) + "`n$Extra") -Name $name -Known $known | Where-Object { -not $accepted -or -not $_.EndsWith($accepted) }
    }
}

Describe 'Read-only' {
    It '<Short> holds only read-only commands' -ForEach $product { Find-Problem $Path | Should -BeNullOrEmpty }

    It '<Short> runs no cloud command' -ForEach $tests {
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($Path, [ref]$null, [ref]$null)
        $names = $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.CommandAst] }, $true) | ForEach-Object { $_.GetCommandName() }
        $names | Where-Object { $_ -match '^(az|azd|m365|curl|wget)(\.\w+)?$|^\w+-(Az|Mg|Entra|AzureAD|Msol|PnP)|^Invoke-(RestMethod|WebRequest|Expression)$' } | Should -BeNullOrEmpty
    }

    It 'fails when a command that changes something appears: <_>' -ForEach @(
        'Update-MgSecurityAlertV2 -AlertId $id -Status resolved'
        'Revoke-MgUserSignInSession -UserId $id'
        'Invoke-RestMethod -Method Patch -Uri $uri'
        'Invoke-WebRequest -Method Post -Uri $uri'
        'az rest --method patch --uri $uri'
        'Remove-Item $path'
        '& $command'
    ) {
        foreach ($file in 'Start-SecurityAlerts.ps1', 'functions/Get-DefenderAlert.ps1', 'functions/SecurityAlerts.psm1') { Find-Problem "$PSScriptRoot/../$file" $_ | Should -Not -BeNullOrEmpty }
    }

    It 'the loader loads only the functions of this folder and Protect-Text' {
        $code = Get-Content "$PSScriptRoot/../functions/SecurityAlerts.psm1" -Raw
        [regex]::Matches($code, 'Get-ChildItem').Count | Should -Be 2
        $code | Should -Match "Get-ChildItem -Path \`$PSScriptRoot -Filter '\*\.ps1'"
        $code | Should -Match "Get-ChildItem -Path \(Join-Path \`$shared 'Private'\) -Filter 'Protect-Text\.ps1'"
    }

    It 'the folder holds no other kind of program' {
        $files = Get-ChildItem "$PSScriptRoot/.." -Recurse -File | Where-Object { $_.FullName -notmatch '[\\/]output[\\/]' }
        $files.Extension | Sort-Object -Unique | Where-Object { $_ -notin '.ps1', '.psm1', '.psd1', '.md', '.json', '.yml', '.kql' } | Should -BeNullOrEmpty
    }

    It '<Name> only reads tables' -ForEach $queries {
        $code = (Get-Content $Path -Raw) -replace '(?m)//.*$', ''
        # A management command starts with a point, such as ".drop table".
        $code | Should -Not -Match '(?m)^\s*\.'
        $code | Should -Not -Match '(?i)externaldata|http_request|evaluate|https?:'
        $code | Should -Match 'SigninLogs|AuditLogs'
        $code | Should -Match 'ago\(Period\)'
    }
    It 'has a query for risky sign-ins, many refusals and new administrators' {
        (Get-ChildItem "$PSScriptRoot/../queries").Name | Sort-Object | Should -Be 'many-refusals.kql', 'new-administrators.kql', 'risky-sign-ins.kql'
    }
}
