BeforeDiscovery {
    $reports = foreach ($language in 'en', 'fr') {
        @{ Name = 'week'; Script = 'Start-EmployeeLifecycle'; Options = @{ Demo = 'Week' }; Language = $language; Code = 0 }
        @{ Name = 'week-applied'; Script = 'Start-EmployeeLifecycle'; Options = @{ Demo = 'Week'; Apply = $true }; Language = $language; Code = 1 }
        @{ Name = 'too-many-departures'; Script = 'Start-EmployeeLifecycle'; Options = @{ Demo = 'TooManyDepartures' }; Language = $language; Code = 1 }
        @{ Name = 'urgent-departure'; Script = 'Start-EmployeeLifecycle'; Options = @{ Demo = 'UrgentDeparture'; Apply = $true }; Language = $language; Code = 0 }
        @{ Name = 'comparison'; Script = 'Start-WeeklyComparison'; Options = @{ Demo = $true; FailOnCritical = $true }; Language = $language; Code = 1 }
    }
}

BeforeAll {
    Import-Module "$PSScriptRoot/../../shared/Shared.psd1"
    Import-Module "$PSScriptRoot/../functions/Lifecycle.psd1"
    . "$PSScriptRoot/helpers/New-DemoContext.ps1"

    # A test must never use the environment of a real pipeline.
    $names = 'TF_BUILD', 'ENVIRONMENT_NAME', 'ENVIRONMENT_ID', 'BUILD_BUILDID', 'SYSTEM_COLLECTIONURI', 'SYSTEM_TEAMPROJECT', 'SYSTEM_ACCESSTOKEN', 'AZURE_CONFIG_DIR'
    $saved = @{}
    foreach ($name in $names) { $saved[$name] = [Environment]::GetEnvironmentVariable($name); [Environment]::SetEnvironmentVariable($name, $null) }

    # An empty folder: whatever happens, a test cannot use the Azure sign-in of the person who runs it.
    $env:AZURE_CONFIG_DIR = "$TestDrive/no-sign-in"
    # The scripts load the modules again. Here they must keep these ones, with their fake network.
    Mock Import-Module {}

    # No test may reach the network or the Azure CLI. A test that needs them replaces these.
    Mock -ModuleName Shared Invoke-WebRequest { throw 'network' }
    Mock -ModuleName Lifecycle Invoke-WebRequest { throw 'network' }
    InModuleScope Shared { $script:azCalls = 0; function script:az { $script:azCalls++; $global:LASTEXITCODE = 0; 'fake' } }

    function Invoke-Script([string] $Script, [hashtable] $Options) {
        $global:LASTEXITCODE = 0
        $folder = "$TestDrive/$([guid]::NewGuid())"
        $log = & "$PSScriptRoot/../$Script.ps1" @Options -OutputFolder $folder *>&1 | Out-String
        $report = Get-ChildItem $folder -Filter *.md -ErrorAction Ignore | Get-Content -Raw
        [pscustomobject]@{ Code = $LASTEXITCODE; Log = $log; Report = $report; Folder = $folder }
    }
}
AfterAll {
    foreach ($name in $names) { [Environment]::SetEnvironmentVariable($name, $saved[$name]) }
    InModuleScope Shared { Remove-Item function:az }
}

Describe 'Demo' {
    It '<Name> in <Language> gives the expected report, without network or sign-in' -ForEach $reports {
        $run = Invoke-Script $Script ($Options + @{ Language = $Language })
        $run.Report | Should -Be (Get-Content "$demo/expected/$Name.$Language.md" -Raw)
        $run.Code | Should -Be $Code
        InModuleScope Shared { $azCalls } | Should -Be 0
        Should -Invoke -ModuleName Shared Invoke-WebRequest -Times 0 -Exactly
        Should -Invoke -ModuleName Lifecycle Invoke-WebRequest -Times 0 -Exactly
    }
    It 'nothing changes with <Case>' -ForEach @(
        @{ Case = 'no option'; Options = @{} }
        @{ Case = '-WhatIf'; Options = @{ WhatIf = $true } }
        @{ Case = '-Apply -WhatIf'; Options = @{ Apply = $true; WhatIf = $true } }
        @{ Case = '-WhatIf:$false'; Options = @{ WhatIf = $false } }
    ) {
        $run = Invoke-Script Start-EmployeeLifecycle ($Options + @{ Demo = 'Week' })
        $run.Report | Should -Match '^\*\*Nothing was changed\.'
        "$($run.Folder)/plan.json" | Should -Exist
    }
    It 'a terminal that is still open uses the new functions, not those of an older version' {
        $folder = "$PSScriptRoot/.."
        $log = pwsh -NoProfile -Command @(
            "Import-Module '$folder/functions/Lifecycle.psd1';"
            "& (Get-Module Lifecycle) { function script:New-LifecycleContext { throw 'older version' } };"
            "& '$folder/Start-EmployeeLifecycle.ps1' -Demo Week -OutputFolder '$TestDrive/open';"
            "& '$folder/Start-WeeklyComparison.ps1' -Demo -OutputFolder '$TestDrive/open'"
        ) *>&1 | Out-String
        $log | Should -Match 'Plan to approve: departures 1, role changes 1, arrivals 1'
        $log | Should -Match '5 items need attention'
        $log | Should -Not -Match 'older version'
    }
    It 'started as a program, "What if" shows no name' {
        # In this case, the preference of the script reaches every module, and PowerShell prints whole objects.
        $log = pwsh -NoProfile -File "$PSScriptRoot/../Start-EmployeeLifecycle.ps1" -Demo Week -WhatIf -Verbose -OutputFolder "$TestDrive/program" *>&1 | Out-String
        $log | Should -Match 'Plan to approve: departures 1, role changes 1, arrivals 1'
        $log | Should -Not -Match 'FirstName|Bouchard|Grace'
    }
}

Describe 'A real run, with a fake network' {
    BeforeAll {
        # The HR file of today: one departure, one role change, one arrival.
        $today = Get-Date
        $rows = Import-Csv "$demo/employees.csv" | Where-Object EmployeeId -NotIn 'E1003', 'E1012', 'E1032'
        foreach ($row in $rows) { $row.EndDate = '' }
        ($rows | Where-Object EmployeeId -EQ 'E1007').EndDate = $today.AddDays(-2).ToString('yyyy-MM-dd')
        ($rows | Where-Object EmployeeId -EQ 'E1031').StartDate = $today.ToString('yyyy-MM-dd')
        $rows | Export-Csv "$TestDrive/today.csv" -UseQuotes Never -Encoding utf8NoBOM
        $files = @{ SettingsPath = "$demo/settings.psd1"; EmployeesPath = "$TestDrive/today.csv" }

        function Start-Fake {
            $script:fake = New-DemoContext { $_.now = [datetime]::UtcNow; $_.users = @($_.users | Where-Object number -NotIn 'E1003', 'E1012') }
            $script:sent = [System.Collections.Generic.List[string]]::new()
            $script:bodies = [System.Collections.Generic.List[string]]::new()
            $script:passes = [System.Collections.Generic.List[string]]::new()
            $script:closed = 'nothing'
            $script:checks = @(@{ type = @{ id = '8c6f20a7-a545-4486-9777-f762fafe0d4d' }; resource = @{ type = 'environment'; id = '7' } })
            $env:TF_BUILD = 'True'
            $env:ENVIRONMENT_NAME = 'operations-approval'
            $env:ENVIRONMENT_ID = '7'
            $env:BUILD_BUILDID = '1234'
            $env:SYSTEM_COLLECTIONURI = 'https://dev.azure.com/demo/'
            $env:SYSTEM_TEAMPROJECT = 'demo'
            $env:SYSTEM_ACCESSTOKEN = 'fake'
        }
        function Get-ApprovedFile {
            $run = Invoke-Script Start-EmployeeLifecycle $files
            $run.Report | Should -Match 'departures 1, role changes 1, arrivals 1'
            "$($run.Folder)/plan.json"
        }
        Mock -ModuleName Shared Invoke-WebRequest {
            if ($Uri.AbsolutePath -like $closed) { return [pscustomobject]@{ StatusCode = 403; Content = '{}'; Headers = @{} } }
            if ($Uri.Host -eq 'dev.azure.com') { $content = ConvertTo-Json @{ value = @($checks) } -Depth 5 }
            else { $content = (& (Get-Module Shared) { Get-DemoReply -Context $args[0] -Uri $args[1] } $fake $Uri).Content }
            [pscustomobject]@{ StatusCode = 200; Content = $content; Headers = @{} }
        }
        Mock -ModuleName Lifecycle Invoke-WebRequest {
            $sent.Add("$Method $($Uri.AbsolutePath)")
            $table = $null
            if ($PesterBoundParameters.ContainsKey('Body')) { $bodies.Add([System.Text.Encoding]::UTF8.GetString($Body)); $table = ConvertFrom-Json $bodies[-1] -AsHashtable }
            $answer = & (Get-Module Lifecycle) { Invoke-DemoChange -Context $args[0] -Method $args[1] -Uri $args[2] -Body $args[3] } $fake "$Method" $Uri $table
            if ($Uri.AbsolutePath -like '*temporaryAccessPassMethods') { $passes.Add($answer.temporaryAccessPass) }
            [pscustomobject]@{ StatusCode = 200; Content = $answer ? (ConvertTo-Json $answer) : '' }
        }
    }
    BeforeEach { Start-Fake }

    It 'applies the approved plan, then has nothing left, and shows no name, password or pass' {
        $plan = Get-ApprovedFile
        $run = Invoke-Script Start-EmployeeLifecycle ($files + @{ Apply = $true; ApprovedPlan = $plan; Verbose = $true; Debug = $true })
        $run.Report | Should -Match '^\*\*Done: departures 1, role changes 1, arrivals 1'
        $run.Code | Should -Be 0
        $sent[0] | Should -Be 'Patch /v1.0/users/b0000000-0000-4000-8000-000000001007'
        $bodies[0] | Should -Match '^\{\s*"accountEnabled":\s*false\s*\}$'

        $secret = ($bodies | ForEach-Object { ConvertFrom-Json $_ -AsHashtable } | Where-Object { $_['passwordProfile'] }).passwordProfile.password
        $secret.Length | Should -Be 64
        $passes.Count | Should -Be 1
        $everything = $run.Log + ((Get-ChildItem $run.Folder, (Split-Path $plan) | Get-Content -Raw) -join '')
        foreach ($hidden in $secret, $passes[0], 'Bouchard', 'Gauthier', 'Élodie', '@demo') { $everything | Should -Not -Match ([regex]::Escape($hidden)) }
        # The log gives counts and the conclusion. The numbers are only in the report.
        $run.Log | Should -Not -Match 'E1007'

        $sent.Clear()
        $again = Invoke-Script Start-EmployeeLifecycle $files
        $again.Report | Should -Match '^\*\*Nothing to change'
        $sent | Should -BeNullOrEmpty
    }
    It 'stops before the sign-in on a computer' {
        $env:TF_BUILD = $null
        InModuleScope Shared { $script:azCalls = 0 }
        $run = Invoke-Script Start-EmployeeLifecycle ($files + @{ Apply = $true })
        $run.Report | Should -Match 'only in the environment operations-approval'
        $run.Code | Should -Be 1
        InModuleScope Shared { $azCalls } | Should -Be 0
    }
    It 'on a computer, a plan without the eligible administrators says so, and can never be approved' {
        $script:closed = '*/roleEligibilityScheduleInstances'
        $env:TF_BUILD = $null
        $run = Invoke-Script Start-EmployeeLifecycle $files
        $run.Report | Should -Match '^\*\*Nothing was changed\. Plan to read, not to apply: departures 1, role changes 1, arrivals 1.*ELIGIBLE ADMINISTRATORS WERE NOT CHECKED\*\*'
        $run.Report | Should -Match 'Only a plan of the pipeline can be approved'
        $run.Code | Should -Be 0
        "$($run.Folder)/plan.json" | Should -Not -Exist
        $sent | Should -BeNullOrEmpty
    }
    It 'on a computer, the list of active administrators is still needed' {
        $script:closed = '*/roleAssignments'
        $env:TF_BUILD = $null
        $run = Invoke-Script Start-EmployeeLifecycle $files
        $run.Report | Should -Match '^\*\*STOPPED, nothing was changed\. Access was refused'
        $run.Code | Should -Be 1
    }
    It 'in the pipeline, no plan, no change and no comparison without the eligible administrators' {
        $plan = Get-ApprovedFile
        $script:closed = '*/roleEligibilityScheduleInstances'
        foreach ($options in $files, ($files + @{ Apply = $true; ApprovedPlan = $plan })) {
            $run = Invoke-Script Start-EmployeeLifecycle $options
            $run.Report | Should -Match '^\*\*STOPPED, nothing was changed\. Access was refused'
            $run.Code | Should -Be 1
            "$($run.Folder)/plan.json" | Should -Not -Exist
        }
        (Invoke-Script Start-WeeklyComparison $files).Report | Should -Match '4 items need attention'
        $sent | Should -BeNullOrEmpty
    }
    It 'changes nothing: <Case>' -ForEach @(
        @{ Case = 'the environment has no approval'; Change = { $script:checks = @() }; Message = 'no active approval' }
        @{ Case = 'the approval is turned off'; Change = { $checks[0].isDisabled = $true }; Message = 'no active approval' }
        @{ Case = 'the approval is on another environment'; Change = { $checks[0].resource.id = '8' }; Message = 'no active approval' }
        @{ Case = 'it is only a check of another kind'; Change = { $checks[0].type.id = 'fe1de3ee-a436-41b4-bb20-f6eb4cb879a7' }; Message = 'no active approval' }
        @{ Case = 'another environment'; Change = { $env:ENVIRONMENT_NAME = 'test' }; Message = 'only in the environment' }
        @{ Case = 'the plan of another run'; Change = { $env:BUILD_BUILDID = '1235' }; Message = 'cannot be used \(run\)' }
        @{ Case = 'the plan of an urgent departure'; Change = { $options.Urgent = 'E1005' }; Message = 'cannot be used \(task\)' }
        @{ Case = 'no plan'; Change = { $options.Remove('ApprovedPlan') }; Message = 'cannot be used \(plan.json\)' }
        @{ Case = 'a plan of two days ago'; Change = { $json = Get-Content $plan -Raw | ConvertFrom-Json; $json.made = [datetime]::UtcNow.AddDays(-2); Set-Content $plan (ConvertTo-Json $json) }; Message = 'cannot be used \(24 h\)' }
        @{ Case = '-WhatIf'; Change = { $options.WhatIf = $true }; Message = 'Nothing was changed' }
        @{ Case = 'five departures'; Change = { $rows | Select-Object -First 5 | ForEach-Object { $_.EndDate = '2026-01-01'; $_.StartDate = '2020-01-01' }; $rows | Export-Csv "$TestDrive/five.csv" -UseQuotes Never; $options.EmployeesPath = "$TestDrive/five.csv" }; Message = 'removes too many people' }
    ) {
        $plan = Get-ApprovedFile
        $options = $files + @{ Apply = $true; ApprovedPlan = $plan }
        . $Change
        $run = Invoke-Script Start-EmployeeLifecycle $options
        $run.Report | Should -Match $Message
        $sent | Should -BeNullOrEmpty
    }
    It 'an error with a private message never reaches the report or the log' {
        Mock -ModuleName Shared Invoke-WebRequest { throw [System.Net.Http.HttpRequestException]::new('jane.doe@example.com') }
        Mock -ModuleName Shared Start-Sleep {}
        $run = Invoke-Script Start-EmployeeLifecycle $files
        $run.Report | Should -Match '^\*\*STOPPED, nothing was changed\. The service did not answer'
        $run.Code | Should -Be 1
        $weekly = Invoke-Script Start-WeeklyComparison ($files + @{ FailOnCritical = $true })
        $weekly.Report | Should -Match '4 items need attention'
        $weekly.Code | Should -Be 1
        $run.Log + $run.Report + $weekly.Log + $weekly.Report | Should -Not -Match 'jane'
    }
    It 'empty settings stop before the sign-in, and still give a report' {
        $empty = (Get-Content "$demo/settings.psd1" -Raw).Replace("'demo.example'", "''")
        Set-Content "$TestDrive/empty.psd1" $empty
        InModuleScope Shared { $script:azCalls = 0 }
        $run = Invoke-Script Start-EmployeeLifecycle @{ SettingsPath = "$TestDrive/empty.psd1"; EmployeesPath = "$TestDrive/today.csv" }
        $run.Report | Should -Match 'A value is missing in the settings \(Domain\)'
        InModuleScope Shared { $azCalls } | Should -Be 0
    }
}
