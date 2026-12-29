BeforeAll { . "$PSScriptRoot/helpers/Find-UnsafeCommand.ps1" }

Describe 'Find-UnsafeCommand' {
    It 'refuses: <_>' -ForEach @(
        'Remove-AzResource -Name x'
        'New-AzVM -Name x'
        'Set-AzKeyVaultSecret -Name x'
        'Stop-AzWebApp -Name x'
        'Update-MgUser -UserId x'
        'Get-AzKeyVaultSecret -Name x -AsPlainText'
        'az group delete --name x'
        'az account set --subscription x'
        'Invoke-RestMethod -Method Post -Uri x'
        'Invoke-WebRequest -Uri x'
        'Remove-Item x'
        'rm x'
        'Set-Content x y'
        'Start-Process x'
        'Invoke-Expression $x'
        'iex $x'
        '& $command'
        '. $command'
        '[System.IO.File]::Delete("x")'
        '[System.Net.Http.HttpClient]::new()'
        '[scriptblock]::Create("x")'
        '$x.Delete()'
        '$x.$method()'
        '$files | ForEach-Object Delete'
        '$files | ForEach-Object -MemberName Delete'
        '$files.ForEach("Delete")'
        '$ExecutionContext.InvokeCommand.NewScriptBlock("x")'
        'function a { Remove-AzResource }'
    ) {
        Find-UnsafeCommand -Code $_ | Should -Not -BeNullOrEmpty
    }

    It 'refuses in the request file: <_>' -ForEach @(
        'Invoke-WebRequest -Method Post -Uri $x'
        'Invoke-WebRequest -Method Get -Uri $x -Body $y'
        'Invoke-WebRequest -Method Get -Uri $x -CustomMethod DELETE'
        'Invoke-WebRequest -Method Get -Uri $x @more'
        'Invoke-WebRequest @all'
    ) {
        Find-UnsafeCommand -Name 'Invoke-HttpGet.ps1' -Code $_ | Should -Not -BeNullOrEmpty
    }

    It 'refuses another call in the files that may run a script: <Name>' -ForEach @{ Name = 'Invoke-Check.ps1' }, @{ Name = 'Shared.psm1' }, @{ Name = 'Start-DailyHealth.ps1' } {
        Find-UnsafeCommand -Name $Name -Code '$command = "Remove-AzResource"; & $command' | Should -Not -BeNullOrEmpty
    }

    It 'refuses another az command in the sign-in file' {
        Find-UnsafeCommand -Name 'Initialize-AccessToken.ps1' -Code 'az group delete --name x' | Should -Not -BeNullOrEmpty
    }

    It 'accepts read-only code' {
        Find-UnsafeCommand -Code 'Get-Content x | ConvertFrom-Json | Where-Object { $_.a -eq [int]1 }' | Should -BeNullOrEmpty
    }

    It 'finds nothing unsafe in the shared functions' {
        $files = Get-ChildItem "$PSScriptRoot/.." -Recurse -Include *.ps1, *.psm1 | Where-Object FullName -NotMatch '[\\/]tests[\\/]'
        $files.Count | Should -BeGreaterThan 20
        $files | ForEach-Object { Find-UnsafeCommand -Code (Get-Content $_ -Raw) -Name $_.Name -Known $files.BaseName } | Should -BeNullOrEmpty
    }
}
