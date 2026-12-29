BeforeAll {
    Import-Module "$PSScriptRoot/../../shared/Shared.psd1"
    Import-Module "$PSScriptRoot/../functions/Lifecycle.psd1"
    . "$PSScriptRoot/helpers/New-DemoContext.ps1"

    function Get-State($Plan, $Number) { ($Plan.People | Where-Object Number -EQ $Number).Steps | ForEach-Object { "$($_.Name) $($_.State)" } }
    function Get-Left($Context, [string] $Urgent) {
        $plan = Get-LifecyclePlan -Context $Context -Employees (Get-DemoEmployee) -Urgent $Urgent
        @($plan.People | ForEach-Object { $_.Steps } | Where-Object { $_ -and $_.IsChange })
    }
}

Describe 'What is sent' {
    It 'an urgent departure blocks and closes the sessions first, and removes the licence last' {
        $context = New-DemoContext
        $null = Invoke-TestRun $context -Urgent E1005
        $id = 'b0000000-0000-4000-8000-000000001005'
        $group = { param($n) "Delete /v1.0/groups/a0000000-0000-4000-8000-0000000000$n/members/$id/`$ref" }
        $context.Sent | Should -Be @(
            "Patch /v1.0/users/$id"
            "Post /v1.0/users/$id/revokeSignInSessions"
            'Delete /subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-lab-data/providers/Microsoft.Authorization/roleAssignments/c0000000-0000-4000-8000-000000000002'
            & $group '07'; & $group '09'; & $group '03'; & $group '05'
        )
    }
    It 'departures come first, then role changes, then arrivals, and nobody is deleted' {
        $context = New-DemoContext
        $null = Invoke-TestRun $context
        ($context.Sent | ForEach-Object { if ($_ -match '1007') { 'E1007' } elseif ($_ -match '1015' -or $_ -match 'members/\$ref' -and $context.Sent.IndexOf($_) -lt 8) { 'E1015' } } | Select-Object -Unique)[0] | Should -Be 'E1007'
        $context.Sent[0] | Should -Match '^Patch .*1007$'
        $context.Sent[-1] | Should -Be 'Put /secrets/pass-E1031'
        $context.Tenant.users.Count | Should -Be 31
        $context.Sent | Where-Object { $_ -match '^Delete .*/members/' } | Should -Match '/\$ref$'
    }
    It 'the second run has nothing to do: <_>' -ForEach '', 'E1005' {
        $context = New-DemoContext
        $null = Invoke-TestRun $context -Urgent $_
        $context.Sent.Count | Should -BeGreaterThan 5
        Get-Left $context $_ | Should -BeNullOrEmpty
        $null = Invoke-TestRun $context -Urgent $_
        $context.Sent | Should -BeNullOrEmpty
    }
    It 'the next HR file gives nothing back after an urgent departure' {
        $context = New-DemoContext
        $null = Invoke-TestRun $context -Urgent E1005
        $person = (Get-LifecyclePlan -Context $context -Employees (Get-DemoEmployee)).People | Where-Object Number -EQ 'E1005'
        $person.Reason | Should -Be 'BlockedButActive'
        $person.Steps | Should -BeNullOrEmpty
    }
    It 'without CanChange, nothing is sent' {
        $context = New-DemoContext
        $plan = Get-LifecyclePlan -Context $context -Employees (Get-DemoEmployee)
        Invoke-LifecyclePlan -Context $context -Plan $plan -Approved @($plan.People.Steps | Where-Object { $_ } | ForEach-Object Key)
        $context.Sent | Should -BeNullOrEmpty
    }
}

Describe 'When something fails' {
    It 'a failed block does not prevent the rest, and the run says NOT BLOCKED' {
        $context = New-DemoContext { $_.refuse = @('Patch *') }
        $plan = Invoke-TestRun $context -Urgent E1005
        Get-State $plan E1005 | Select-Object -First 3 | Should -Be 'BlockSignIn Failed', 'RevokeSessions Done', 'RemoveAzureRole Done'
        $headline = Get-PlanHeadline -Context $context -Plan $plan -Urgent
        $headline.IsBad | Should -BeTrue
        $headline.Text | Should -Match '^NOT BLOCKED'
    }
    It 'an administrator is not blocked, and the run says so' {
        $context = New-DemoContext
        $plan = Invoke-TestRun $context -Urgent E1020
        $context.Sent | Should -BeNullOrEmpty
        (Get-PlanHeadline -Context $context -Plan $plan -Urgent).Text | Should -Match '^NOT BLOCKED'
    }
    It 'a person cannot stop their own block by joining a group after the approval' {
        $context = New-DemoContext
        $plan = Invoke-TestRun $context -Urgent E1005 -BeforeApply { (Get-DemoUser $_ 'E1005').groups += 'lab-app-accounting' }
        $states = Get-State $plan E1005
        $states[0] | Should -Be 'BlockSignIn Done'
        $states | Should -Contain 'RemoveGroup NotApproved'
        (Get-PlanHeadline -Context $context -Plan $plan -Urgent).Text | Should -Match '^NOT FINISHED'
    }
    It 'a role change that is not the approved one is not started' {
        $context = New-DemoContext
        $plan = Invoke-TestRun $context -BeforeApply { (Get-DemoUser $_ 'E1015').groups += 'lab-app-tickets' }
        Get-State $plan E1015 | Select-Object -Unique | Should -Be 'AddGroup NotApproved', 'RemoveGroup NotApproved'
        Get-State $plan E1007 | Should -Contain 'BlockSignIn Done'
    }
    It 'an add that fails stops this person before anything is removed, and the next run finishes' {
        $context = New-DemoContext { $_.refuse = @('Post */groups/a0000000-0000-4000-8000-000000000002/*') }
        $plan = Invoke-TestRun $context
        Get-State $plan E1015 | Should -Be 'AddGroup Failed', 'AddGroup NotTried', 'RemoveGroup NotTried', 'RemoveGroup NotTried'
        Get-State $plan E1007 | Should -Not -Contain 'RemoveGroup Failed'
        $context.Tenant.refuse = @()
        $null = Invoke-TestRun $context
        Get-Left $context | Should -BeNullOrEmpty
    }
    It 'if the vault refuses the pass, the pass is deleted and the next run makes a new one' {
        $context = New-DemoContext { $_.refuse = @('Put *') }
        $plan = Invoke-TestRun $context
        (Get-State $plan E1031)[-1] | Should -Be 'CreatePass Failed'
        (Get-DemoUser $context.Tenant E1031).passes | Should -BeNullOrEmpty
        $context.Tenant.refuse = @()
        $null = Invoke-TestRun $context
        $context.Sent | Should -Contain 'Put /secrets/pass-E1031'
    }
    It 'the old licence is kept until the new one is active' {
        $employees = Get-DemoEmployee { param($row) $row.E1015.Department = 'IT' }
        $context = New-DemoContext { $_.licenceState = 'Error' }
        Get-State (Invoke-TestRun $context $employees) E1015 | Select-Object -Last 1 | Should -Be 'RemoveLicenceGroup Failed'
        (Get-DemoUser $context.Tenant E1015).groups | Should -Contain 'lab-licence-standard'
        $context = New-DemoContext
        Get-State (Invoke-TestRun $context $employees) E1015 | Select-Object -Last 1 | Should -Be 'RemoveLicenceGroup Done'
    }
}

Describe 'The door' {
    BeforeAll {
        function Open-Door([scriptblock] $Change, $Name = 'BlockSignIn', $Target = '') {
            $context = New-DemoContext
            $plan = Get-LifecyclePlan -Context $context -Employees (Get-DemoEmployee)
            $context.CanChange = $true
            $person = $plan.People | Where-Object Number -EQ 'E1007'
            $step = [pscustomobject]@{ Name = $Name; Target = $Target; Values = @() }
            if ($Change) { . $Change }
            try { & (Get-Module Lifecycle) { Send-Change -Context $args[0] -Person $args[1] -Step $args[2] } $context $person $step; 'open' }
            catch { "$($_.Exception.Data['Reason']): $($_.Exception.Data['Detail'])" }
            $context.Sent
        }
    }
    It 'opens for a checked person' { Open-Door | Should -Be 'open', 'Patch /v1.0/users/b0000000-0000-4000-8000-000000001007' }
    It 'stays closed: <Case>' -ForEach @(
        @{ Case = 'not a real run'; Change = { $context.CanChange = $false }; Why = 'CanChange' }
        @{ Case = 'a text instead of true'; Change = { $context.CanChange = 'true' }; Why = 'CanChange' }
        @{ Case = 'an administrator'; Change = { $person.IsAdministrator = $true }; Why = 'Administrator' }
        @{ Case = 'administrator not checked'; Change = { $person.IsAdministrator = $null }; Why = 'Administrator' }
        @{ Case = 'eligible administrators not checked'; Change = { $context.EligibleUnknown = $true }; Why = 'Administrator' }
        @{ Case = 'a name without lab-'; Change = { $person.Account.Login = 'E1007@demo.example' }; Why = 'Account' }
        @{ Case = 'the account of somebody else'; Change = { $person.Account.Login = 'lab-E1001@demo.example' }; Why = 'Account' }
        @{ Case = 'an id that is not one'; Change = { $person.Account.Id = '../users' }; Why = 'Account' }
        @{ Case = 'adding a group that is not in the settings'; Name = 'AddGroup'; Target = 'a0000000-0000-4000-8000-000000000010'; Why = 'Group' }
        @{ Case = 'removing a dynamic group'; Name = 'RemoveGroup'; Target = 'a0000000-0000-4000-8000-000000000010'; Why = 'Group' }
        @{ Case = 'removing the Azure role of a group'; Name = 'RemoveAzureRole'; Target = '/subscriptions/00000000-0000-0000-0000-000000000000/providers/Microsoft.Authorization/roleAssignments/c0000000-0000-4000-8000-000000000003'; Why = 'Azure role' }
        @{ Case = 'deleting an account'; Name = 'DeleteAccount'; Why = 'DeleteAccount' }
        @{ Case = 'opening an account'; Name = 'OpenAccount'; Why = 'OpenAccount' }
    ) { Open-Door $Change ($Name ? $Name : 'BlockSignIn') $Target | Should -Be "Door: $Why" }
}

Describe 'Invoke-ChangeRequest, with a fake network' {
    BeforeAll {
        function Send-Test([int[]] $Status, [switch] $Patient, [string] $Method = 'Post') {
            $script:answers = [System.Collections.Generic.Queue[int]]::new($Status)
            $context = New-DemoContext
            $context.IsDemo = $false
            $context.Tokens['Graph'] = [securestring]::new()
            try {
                & (Get-Module Lifecycle) { Invoke-ChangeRequest -Context $args[0] -Service Graph -Method $args[1] -Uri 'https://graph.microsoft.com/v1.0/users' -Body @{ name = 'Zoé' } -Patient:$args[2] } $context $Method ([bool]$Patient)
                'ok'
            }
            catch { "$($_.Exception.Data['Reason']): $($_.Exception.Data['Detail'])" }
        }
        Mock -ModuleName Lifecycle Start-Sleep {}
        Mock -ModuleName Lifecycle Invoke-WebRequest {
            $status = $answers.Dequeue()
            if (-not $status) { throw 'jane.doe@example.com is not reachable' }
            [pscustomobject]@{ StatusCode = $status; Content = '' }
        }
    }
    It 'answers <Status> give: <Expected>' -ForEach @(
        @{ Status = 204; Expected = 'ok' }, @{ Status = 429, 503, 201; Expected = 'ok' }
        @{ Status = 403; Expected = 'AccessDenied: HTTP 403, graph.microsoft.com' }
        @{ Status = 404; Expected = 'NotFound: HTTP 404, graph.microsoft.com' }
        @{ Status = 500, 500, 500, 500, 500; Expected = 'ServiceError: HTTP 500, graph.microsoft.com' }
        @{ Status = 0; Expected = 'NoAnswer: graph.microsoft.com' }
    ) { Send-Test $Status | Should -Be $Expected }
    It 'waits for an account that was just created, and accepts that something is already gone' {
        Send-Test 404, 404, 204 -Patient | Should -Be 'ok'
        Send-Test 404 -Method Delete | Should -Be 'ok'
    }
    It 'sends JSON in UTF-8, without following another address' {
        $null = Send-Test 204
        Should -Invoke -ModuleName Lifecycle Invoke-WebRequest -Times 1 -Exactly -ParameterFilter {
            $ContentType -eq 'application/json' -and $MaximumRedirection -eq 0 -and [System.Text.Encoding]::UTF8.GetString($Body) -match 'Zoé'
        }
    }
}
