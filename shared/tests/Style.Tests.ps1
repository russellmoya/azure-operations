BeforeDiscovery {
    $root = (Resolve-Path "$PSScriptRoot/../..").ProviderPath
    $folders = Get-ChildItem $root -Directory | Where-Object { Get-ChildItem $_ -Recurse -Include *.ps1, *.psm1, *.psd1 } | ForEach-Object Name
}

Describe 'Style' {
    BeforeAll {
        Import-Module PSScriptAnalyzer
        $root = (Resolve-Path "$PSScriptRoot/../..").ProviderPath
    }
    It 'is correct in <_>' -ForEach $folders {
        $found = Invoke-ScriptAnalyzer -Path (Join-Path $root $_) -Recurse -Settings (Join-Path $root 'PSScriptAnalyzerSettings.psd1') |
            # In Pester, a variable set in BeforeAll is used in another block. The rule does not see it.
            Where-Object { -not ($_.RuleName -eq 'PSUseDeclaredVarsMoreThanAssignments' -and $_.ScriptName -like '*.Tests.ps1') }
        $found | ForEach-Object { "$($_.ScriptName):$($_.Line) $($_.RuleName)" } | Should -BeNullOrEmpty
    }
}
