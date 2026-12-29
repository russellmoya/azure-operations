# Proves that this folder, and the shared functions it uses, cannot change anything.
BeforeDiscovery {
    $root = (Resolve-Path "$PSScriptRoot/../..").ProviderPath
    $scripts = foreach ($folder in '01-daily-health', 'shared') {
        Get-ChildItem (Join-Path $root $folder) -Recurse -Include *.ps1, *.psm1 | ForEach-Object {
            @{ Path = $_.FullName; Short = [System.IO.Path]::GetRelativePath($root, $_.FullName).Replace('\', '/') }
        }
    }
    $product = $scripts | Where-Object { $_.Short -notmatch '/tests/' }
    $tests = $scripts | Where-Object { $_.Short -match '/tests/' }
}

BeforeAll {
    . "$PSScriptRoot/../../shared/tests/helpers/Find-UnsafeCommand.ps1"
    $known = Get-ChildItem "$PSScriptRoot/../../shared/Public", "$PSScriptRoot/../../shared/Private" -Filter *.ps1 | ForEach-Object BaseName
}

Describe 'Read-only' {
    It '<Short> holds only read-only commands' -ForEach $product {
        Find-UnsafeCommand -Code (Get-Content $Path -Raw) -Name (Split-Path $Path -Leaf) -Known $known | Should -BeNullOrEmpty
    }

    It '<Short> runs no cloud command' -ForEach $tests {
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($Path, [ref]$null, [ref]$null)
        $names = $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.CommandAst] }, $true) | ForEach-Object { $_.GetCommandName() }
        $names | Where-Object { $_ -match '^(az|azd|m365|curl|wget)(\.\w+)?$|^\w+-(Az|Mg|Entra|AzureAD|Msol|PnP)|^Invoke-(RestMethod|WebRequest|Expression)$' } | Should -BeNullOrEmpty
    }

    It 'fails when a check gets a command that changes something: <_>' -ForEach 'Remove-AzResource -ResourceId $id', 'az vm delete --ids $id', 'Invoke-RestMethod -Method Patch -Uri $uri' {
        $code = Get-Content "$PSScriptRoot/../checks/Backups.ps1" -Raw
        $before = @(Find-UnsafeCommand -Code $code -Name 'Backups.ps1' -Known $known).Count
        Find-UnsafeCommand -Code "$code`n$_" -Name 'Backups.ps1' -Known $known | Should -HaveCount ($before + 1)
    }

    It 'the folder holds no other kind of program' {
        $files = Get-ChildItem "$PSScriptRoot/.." -Recurse -File | Where-Object { $_.FullName -notmatch '[\\/]output[\\/]' }
        $files.Extension | Sort-Object -Unique | Where-Object { $_ -notin '.ps1', '.psd1', '.md', '.json', '.yml' } | Should -BeNullOrEmpty
    }
}
