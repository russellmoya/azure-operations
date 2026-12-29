# Proves that this folder, and the shared functions it uses, cannot change anything.
BeforeDiscovery {
    $root = (Resolve-Path "$PSScriptRoot/../..").ProviderPath
    $scripts = foreach ($folder in '06-costs-and-licences', 'shared') {
        Get-ChildItem (Join-Path $root $folder) -Recurse -Include *.ps1, *.psm1 | ForEach-Object {
            @{ Path = $_.FullName; Short = [System.IO.Path]::GetRelativePath($root, $_.FullName).Replace('\', '/') }
        }
    }
    $product = $scripts | Where-Object { $_.Short -notmatch '/tests/' }
    $tests = $scripts | Where-Object { $_.Short -match '/tests/' }
}

BeforeAll {
    . "$PSScriptRoot/../../shared/tests/helpers/Find-UnsafeCommand.ps1"
    $folders = "$PSScriptRoot/../../shared/Public", "$PSScriptRoot/../../shared/Private", "$PSScriptRoot/../functions"
    $known = Get-ChildItem $folders -Filter *.ps1 | ForEach-Object BaseName
    $manifest = Import-PowerShellDataFile "$PSScriptRoot/../functions/Costs.psd1"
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

    It 'fails when a check gets a command that changes something: <_>' -ForEach @(
        'Remove-AzResource -ResourceId $id'
        'Remove-AzDisk -ResourceGroupName $group -DiskName $name -Force'
        'Set-MgUserLicense -UserId $id -RemoveLicenses $sku -AddLicenses @()'
        'az vm delete --ids $id'
        'Invoke-RestMethod -Method Patch -Uri $uri'
        'Invoke-WebRequest -Method Delete -Uri $uri'
        '& $command'
    ) {
        $code = Get-Content "$PSScriptRoot/../checks/UnattachedResources.ps1" -Raw
        Find-UnsafeCommand -Code $code -Name 'UnattachedResources.ps1' -Known $known | Should -BeNullOrEmpty
        Find-UnsafeCommand -Code "$code`n$_" -Name 'UnattachedResources.ps1' -Known $known | Should -HaveCount 1
    }

    It 'the folder holds no other kind of program' {
        $files = Get-ChildItem "$PSScriptRoot/.." -Recurse -File | Where-Object { $_.FullName -notmatch '[\\/]output[\\/]' }
        $files.Extension | Sort-Object -Unique | Where-Object { $_ -notin '.ps1', '.psd1', '.md', '.json', '.yml' } | Should -BeNullOrEmpty
    }
}

Describe 'functions/Costs.psd1' {
    It 'loads every function of this folder, and nothing else except Protect-Text' {
        $files = Get-ChildItem "$PSScriptRoot/../functions/*.ps1" | ForEach-Object Name
        $manifest.NestedModules | Sort-Object | Should -Be (@($files) + '../../shared/Private/Protect-Text.ps1' | Sort-Object)
        $manifest.NestedModules[0] | Should -Be 'Set-Strict.ps1'
        # Nothing else can load code.
        foreach ($key in 'RootModule', 'ScriptsToProcess', 'RequiredModules', 'RequiredAssemblies') { $manifest.Keys | Should -Not -Contain $key }
    }
    It 'gives every function to the checks, and each file holds the function of its name' {
        $names = Get-ChildItem "$PSScriptRoot/../functions/*.ps1" | Where-Object Name -NE 'Set-Strict.ps1' | ForEach-Object BaseName
        $manifest.FunctionsToExport | Sort-Object | Should -Be ($names | Sort-Object)
        foreach ($name in $names) { Get-Content "$PSScriptRoot/../functions/$name.ps1" -Raw | Should -Match "^function $name \{" }
    }
    It 'has no function with the same name as a shared one' {
        $shared = Get-ChildItem "$PSScriptRoot/../../shared/Public", "$PSScriptRoot/../../shared/Private" -Filter *.ps1 | ForEach-Object BaseName
        $manifest.FunctionsToExport | Where-Object { $_ -in $shared } | Should -BeNullOrEmpty
    }
}

Describe 'Permissions in the README' {
    It 'only read' {
        $readme = Get-Content "$PSScriptRoot/../README.md" -Raw
        $azure = [regex]::Matches($readme, 'Microsoft\.\w+/[\w/]+') | ForEach-Object Value | Sort-Object -Unique
        $azure | Should -Not -BeNullOrEmpty
        $azure | Where-Object { $_ -notmatch '(?i)/read$' } | Should -BeNullOrEmpty
        $graph = [regex]::Matches($readme, '\b[A-Z]\w+\.(Read|Write|ReadWrite|Manage)\w*\.\w+\b') | ForEach-Object Value | Sort-Object -Unique
        $graph | Should -Not -BeNullOrEmpty
        $graph | Where-Object { $_ -match 'Write|Manage' } | Should -BeNullOrEmpty
    }
}
