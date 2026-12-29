BeforeDiscovery {
    $folder = (Resolve-Path "$PSScriptRoot/..").ProviderPath
    $scripts = Get-ChildItem $folder -Recurse -Include *.ps1, *.psm1 | Where-Object { $_.FullName -notmatch '[\\/](output|tests)[\\/]' } |
        ForEach-Object { @{ Path = $_.FullName; Name = $_.Name } }
}

BeforeAll {
    . "$PSScriptRoot/../../shared/tests/helpers/Find-UnsafeCommand.ps1"
    $known = @(Get-ChildItem "$PSScriptRoot/../../shared/Public", "$PSScriptRoot/../../shared/Private", "$PSScriptRoot/../functions" -Filter *.ps1 | ForEach-Object BaseName)
    $en = Import-PowerShellDataFile "$PSScriptRoot/../text/en.psd1"
    $fr = Import-PowerShellDataFile "$PSScriptRoot/../text/fr.psd1"
    $code = Get-ChildItem "$PSScriptRoot/.." -Recurse -Include *.ps1 | Where-Object FullName -NotMatch '[\\/](output|tests)[\\/]' | Get-Content -Raw
}

Describe 'Code' {
    It '<Name>: only one function sends a change, and only the door calls it' -ForEach $scripts {
        $text = Get-Content $Path -Raw
        if ($Name -ne 'Invoke-ChangeRequest.ps1') { $text | Should -Not -Match 'Invoke-WebRequest|Invoke-RestMethod|HttpClient|WebClient' }
        if ($Name -notin 'Invoke-ChangeRequest.ps1', 'Send-Change.ps1') { $text | Should -Not -Match 'Invoke-ChangeRequest' }
        if ($Name -notin 'Send-Change.ps1', 'Invoke-LifecyclePlan.ps1') { $text | Should -Not -Match '\bSend-Change -Context' }
    }
    It '<Name> holds no other command that changes something' -ForEach $scripts {
        $allowed = 'Add-Member|ConvertFrom-Csv'
        # Types that this task needs. The invented tenant and the password are made in memory.
        $types = 'AllowEmptyCollection|System.DateOnly|System.TimeOnly|System.Text.UTF8Encoding|System.Convert|System.Security.Cryptography.RandomNumberGenerator|char'
        Find-UnsafeCommand -Code (Get-Content $Path -Raw) -Name $Name -Known $known | Where-Object {
            $_ -notmatch "($allowed) is not in the list" -and $_ -notmatch "the type \[($types)\]" -and
            -not ($Name -eq 'Invoke-ChangeRequest.ps1' -and $_ -match 'Invoke-WebRequest is not allowed') -and
            -not ($Name -eq 'Lifecycle.psm1' -and $_ -match '\. \$file\.FullName')
        } | Should -BeNullOrEmpty
    }
    It 'the weekly comparison has no option to change anything' {
        (Get-Command "$PSScriptRoot/../Start-WeeklyComparison.ps1").Parameters.Keys | Should -Not -Contain 'Apply'
        Get-Content "$PSScriptRoot/../Start-WeeklyComparison.ps1" -Raw | Should -Not -Match 'CanChange|Invoke-LifecyclePlan'
    }
    It 'the safety rules have the values that were asked' {
        Import-Module "$PSScriptRoot/../functions/Lifecycle.psd1"
        $rule = Get-SafetyRule
        $rule.Prefix, $rule.MaxDepartures, $rule.MaxPercent, $rule.Environment | Should -Be 'lab-', 3, 10, 'operations-approval'
    }
}

Describe 'Texts' {
    It 'exist in both languages, with the same values' {
        Compare-Object @($en.Keys) @($fr.Keys) | Should -BeNullOrEmpty
        foreach ($key in $en.Keys) {
            $values = foreach ($text in $en[$key], $fr[$key]) { ([regex]::Matches($text, '\{\d\}').Value | Sort-Object -Unique) -join ',' }
            $values[0] | Should -Be $values[1] -Because $key
        }
    }
    It 'each reason and each key of the code has its text' {
        foreach ($reason in [regex]::Matches($code, "-Reason (\w+)|Reason = '(\w+)'|\{ '(\w+)' \}").Groups | Where-Object { $_.Name -ne '0' -and $_.Success } | ForEach-Object Value) {
            if ($en.ContainsKey("Refused.$reason.What")) { continue }
            if ($reason -cmatch '^(Post|Patch|Put|Delete|CanChange|Account|Group|Azure|Arrival|RoleChange|Direct|Dynamic|ByHand|Planned|Listed|RemoveLicenceGroup|RemoveGroup)$') { continue }
            $en.Keys | Should -Contain "Reason.$reason"
            $en.Keys | Should -Contain "Fix.$reason"
        }
        foreach ($key in [regex]::Matches($code, "-Key '([\w.]+)'") | ForEach-Object { $_.Groups[1].Value }) { $en.Keys | Should -Contain $key }
    }
}

Describe 'pipeline.yml' {
    BeforeAll { $yaml = (Get-Content "$PSScriptRoot/../pipeline.yml" -Raw) -replace '(?m)^\s*#.*$', '' }

    It 'starts by hand, and every Monday from main' {
        $yaml | Should -Match '(?m)^trigger: none'
        $yaml | Should -Match '(?m)^pr: none'
        $yaml | Should -Match "cron: '40 10 \* \* 1'"
        $yaml | Should -Match 'always: true'
        $yaml | Should -Match '(?m)^\s+default: plan'
    }
    It 'the weekly run holds only the comparison, with the connection that can only read' {
        $comparison, $rest = $yaml -split '- \$\{\{ else \}\}:\r?\n\s+- stage: Plan'
        $comparison | Should -Match "eq\(variables\['Build.Reason'\], 'Schedule'\)"
        $comparison | Should -Match 'Start-WeeklyComparison\.ps1'
        $comparison | Should -Not -Match 'employee-lifecycle-write|-Apply'
        $rest | Should -Not -BeNullOrEmpty
    }
    It 'only the stage with the approval can change something' {
        $before, $apply = $yaml -split '- stage: Apply'
        $before | Should -Not -Match 'employee-lifecycle-write|-Apply'
        $apply | Should -Match 'environment: operations-approval'
        $apply | Should -Match 'azureSubscription: azure-employee-lifecycle-write'
        $apply | Should -Match "eq\(variables\['Build.SourceBranch'\], 'refs/heads/main'\)"
        $apply | Should -Match 'lockBehavior: sequential'
        $apply | Should -Match '-Apply -ApprovedPlan'
    }
    It 'never writes the typed number in a command' {
        [regex]::Matches($yaml, 'parameters\.employee').Count | Should -Be 2
        [regex]::Matches($yaml, 'EMPLOYEE: \$\{\{ parameters\.employee \}\}').Count | Should -Be 2
    }
    It 'names files that exist' {
        foreach ($path in [regex]::Matches($yaml, 'scriptPath: (\S+)') | ForEach-Object { $_.Groups[1].Value }) { "$PSScriptRoot/../../$path" | Should -Exist }
    }
}
