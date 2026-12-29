BeforeAll {
    Import-Module "$PSScriptRoot/../../shared/Shared.psd1"
    Import-Module "$PSScriptRoot/../functions/Lifecycle.psd1"
    . "$PSScriptRoot/helpers/New-DemoContext.ps1"

    function Get-Person($Number, $Context = (New-DemoContext), $Employees = (Get-DemoEmployee)) {
        (Get-LifecyclePlan -Context $Context -Employees $Employees).People | Where-Object Number -EQ $Number
    }
    function Get-Reason([scriptblock] $Code) {
        try { $null = & $Code; 'no error' } catch { "$($_.Exception.Data['Reason']): $($_.Exception.Data['Detail'])" }
    }
}

Describe 'The HR file' {
    BeforeAll {
        $header = 'EmployeeId,FirstName,LastName,Department,ManagerId,StartDate,EndDate'
        function Read-Row([string[]] $Lines) {
            Set-Content "$TestDrive/file.csv" $Lines -Encoding utf8NoBOM
            Get-Reason { Import-EmployeeFile -Path "$TestDrive/file.csv" -Departments $departments }
        }
    }
    It 'accepts a good row, and ignores a column that it does not need' {
        Read-Row "$header,Salary", 'E2001,Zoé,Test,Sales,,2027-01-04,,1' | Should -Be 'no error'
    }
    It 'refuses <Case>, with the line and the column' -ForEach @(
        @{ Case = 'an unknown department'; Row = 'E2001,Zoé,Secret,Slaes,,2027-01-04,'; Expected = 'EmployeeFile: L2 Department' }
        @{ Case = 'a date in another format'; Row = 'E2001,Zoé,Secret,Sales,,03/04/2027,'; Expected = 'EmployeeFile: L2 StartDate' }
        @{ Case = 'a last day before the first day'; Row = 'E2001,Zoé,Secret,Sales,,2027-01-04,2026-01-04'; Expected = 'EmployeeFile: L2 EndDate' }
        @{ Case = 'an empty name'; Row = 'E2001,,Secret,Sales,,2027-01-04,'; Expected = 'EmployeeFile: L2 FirstName' }
        @{ Case = 'a number that is not one'; Row = 'Secret,Zoé,Test,Sales,,2027-01-04,'; Expected = 'EmployeeFile: L2 EmployeeId' }
    ) { Read-Row $header, $Row | Should -Be $Expected }
    It 'refuses two rows for one person, a missing column, a wrong encoding and an empty file' {
        Read-Row $header, 'E2001,A,B,Sales,,2027-01-04,', 'E2001,A,B,Sales,,2027-01-04,2027-01-05' | Should -Be 'EmployeeFile: L3 EmployeeId'
        Read-Row 'EmployeeId,FirstName', 'E2001,A' | Should -Match 'LastName, Department'
        Read-Row $header | Should -Be 'EmptyFile: '
        [System.IO.File]::WriteAllBytes("$TestDrive/latin.csv", [System.Text.Encoding]::Latin1.GetBytes("$header`nE2001,Zoé,B,Sales,,2027-01-04,`n"))
        Get-Reason { Import-EmployeeFile -Path "$TestDrive/latin.csv" -Departments $departments } | Should -Be 'EmployeeFile: UTF-8'
    }
    It 'the file of the repository has the right columns' {
        Get-Content "$PSScriptRoot/../employees.csv" -TotalCount 1 | Should -Be $header
    }
}

Describe 'The settings' {
    It 'the real file is valid' { { Import-LifecycleSetting -Path "$PSScriptRoot/../settings.psd1" } | Should -Not -Throw }
    It 'refuses <To>' -ForEach @(
        @{ From = "Group = 'lab-sales'"; To = "Group = 'sales'"; Message = 'must start with lab-' }
        @{ From = "'demo.example'"; To = "'demo'"; Message = 'Domain' }
        @{ From = "'08:00'"; To = "'8h'"; Message = 'PassStart' }
        @{ From = "Access = @('lab-app-crm') }"; To = 'Access = @() }'; Message = 'Departments.Sales.Access is empty' }
    ) {
        $text = Get-Content "$demo/settings.psd1" -Raw
        $text.Contains($From) | Should -BeTrue
        Set-Content "$TestDrive/settings.psd1" $text.Replace($From, $To)
        { Import-LifecycleSetting -Path "$TestDrive/settings.psd1" } | Should -Throw "*$Message*"
    }
    It 'an empty value stops the run: <_>' -ForEach 'Domain', 'Subscriptions', 'PassVault', 'Departments' {
        $context = New-DemoContext
        $context.Settings[$_] = $null
        Get-Reason { Get-LifecyclePlan -Context $context -Employees (Get-DemoEmployee) } | Should -Be "NothingConfigured: $_"
    }
    It 'refuses a group that could make an administrator, or that the tool cannot change: <Case>' -ForEach @(
        @{ Case = 'can hold a role'; Change = { $_.groups[0].isAssignableToRole = $true }; Expected = 'GroupNotAllowed: lab-sales' }
        @{ Case = 'dynamic'; Change = { $_.groups[0].groupTypes = @('DynamicMembership') }; Expected = 'GroupNotAllowed: lab-sales' }
        @{ Case = 'from the local directory'; Change = { $_.groups[0].onPremisesSyncEnabled = $true }; Expected = 'GroupNotAllowed: lab-sales' }
        @{ Case = 'mailing list'; Change = { $_.groups[0].mailEnabled = $true }; Expected = 'GroupNotAllowed: lab-sales' }
        @{ Case = 'owner of the subscription'; Change = { $_.azureRoles[2].properties.roleDefinitionId = $_.roleDefinitions[2].id }; Expected = 'GroupNotAllowed: lab-it' }
        @{ Case = 'missing'; Change = { $_.groups[0].displayName = 'lab-other' }; Expected = 'GroupNotFound: lab-sales' }
        @{ Case = 'twice'; Change = { $_.groups[1].displayName = 'lab-sales' }; Expected = 'GroupNotFound: lab-(sales|finance)' }
    ) { Get-Reason { Get-Person E1001 (New-DemoContext $Change) } | Should -Match $Expected }
}

Describe 'The plan' {
    It 'leaves alone a person whose access is right' { (Get-Person E1001).Kind | Should -Be 'None' }
    It 'a departure keeps the licence for the end, after the lists' {
        (Get-Person E1007).Steps.Name | Should -Be 'BlockSignIn', 'RevokeSessions', 'RemoveAzureRole', 'RemoveGroup', 'RemoveGroup', 'ListDevices', 'ListMailbox', 'ListFiles', 'RemoveLicenceGroup'
    }
    It 'a role change adds before it removes' {
        (Get-Person E1015).Steps.Name | Should -Be 'AddGroup', 'AddGroup', 'RemoveGroup', 'RemoveGroup'
    }
    It 'an arrival creates the account, the groups, then the pass' {
        (Get-Person E1031).Steps.Name | Should -Be 'CreateAccount', 'AddGroup', 'AddGroup', 'AddGroup', 'CreatePass'
    }
    It 'an account is created from 7 days before to 14 days after the first day: <Day> gives <Kind>' -ForEach @(
        @{ Day = '2027-01-19'; Kind = 'Arrival' }, @{ Day = '2027-01-20'; Kind = 'Later' }
        @{ Day = '2026-12-29'; Kind = 'Arrival' }, @{ Day = '2026-12-28'; Kind = 'Refused' }
    ) { (Get-Person E1031 -Employees (Get-DemoEmployee { param($row) $row.E1031.FirstDay = [DateOnly]$Day })).Kind | Should -Be $Kind }
    It 'the last day ends at midnight in Montreal, not in UTC: at <Now> the result is <Kind>' -ForEach @(
        @{ Now = '2027-01-12T04:30:00Z'; Kind = 'None' }, @{ Now = '2027-01-12T05:30:00Z'; Kind = 'Departure' }
    ) { (Get-Person E1007 (New-DemoContext { $_.now = [datetime]::Parse($Now).ToUniversalTime() }.GetNewClosure())).Kind | Should -Be $Kind }
    It 'a person missing from the file is reported, never removed' {
        $plan = Get-LifecyclePlan -Context (New-DemoContext) -Employees @(Get-DemoEmployee | Where-Object Number -NE 'E1001')
        $plan.NoRow | Should -Be 'E1001'
        $plan.People.Number | Should -Not -Contain 'E1001'
    }
    It 'closes the sessions again if an administrator only blocked the account by hand' {
        $context = New-DemoContext { $user = Get-DemoUser $_ 'E1003'; $user.sessionsClosed = [datetime]'2026-06-01' }
        (Get-Person E1003 $context).Steps.Name | Should -Be 'RevokeSessions', 'ListDevices'
    }
}

Describe 'Refused, without any step' {
    It '<Number> <Case>: <Reason>' -ForEach @(
        @{ Case = 'has an active Entra role'; Number = 'E1020'; Reason = 'Administrator'; Change = {} }
        @{ Case = 'has an eligible Entra role'; Number = 'E1007'; Reason = 'Administrator'; Change = { $_.eligibleRoles = @([pscustomobject]@{ principalId = (Get-DemoUser $_ 'E1007').id }) } }
        @{ Case = 'is in a group with an Entra role'; Number = 'E1007'; Reason = 'Administrator'; Change = { $_.roles += [pscustomobject]@{ principalId = $_.groups[9].id } } }
        @{ Case = 'is in a group that can hold a role'; Number = 'E1007'; Reason = 'Administrator'; Change = { $_.groups[9].isAssignableToRole = $true } }
        @{ Case = 'is owner of one resource group'; Number = 'E1007'; Reason = 'Administrator'; Change = { $_.azureRoles[0].properties.roleDefinitionId = $_.roleDefinitions[2].id } }
        @{ Case = 'can change the whole subscription'; Number = 'E1007'; Reason = 'Administrator'; Change = { $_.azureRoles[0].properties.scope = '/subscriptions/00000000-0000-0000-0000-000000000000' } }
        @{ Case = 'is blocked but active'; Number = 'E1012'; Reason = 'BlockedButActive'; Change = {} }
        @{ Case = 'has another name'; Number = 'E1007'; Reason = 'NameDiffers'; Change = { (Get-DemoUser $_ 'E1007').name = 'Somebody Else' } }
        @{ Case = 'lost the number of the account'; Number = 'E1007'; Reason = 'WrongAccount'; Change = { (Get-DemoUser $_ 'E1007').number = '' } }
        @{ Case = 'has an account without lab-'; Number = 'E1031'; Reason = 'WrongAccount'; Change = { $user = Get-DemoUser $_ 'E1001'; $user.number = 'E1031'; $user.login = 'alice@demo.example' } }
        @{ Case = 'comes from the local directory'; Number = 'E1007'; Reason = 'Synchronised'; Change = { (Get-DemoUser $_ 'E1007').synced = $true } }
    ) {
        $person = Get-Person $Number (New-DemoContext $Change)
        $person.Kind | Should -Be 'Refused'
        $person.Reason | Should -Be $Reason
        $person.Steps | Should -BeNullOrEmpty
    }
    It 'an empty list of roles means "no access", and stops the run' {
        Get-Reason { Get-Person E1001 (New-DemoContext { $_.roles = @() }) } | Should -Be 'NothingVisible: Entra roles'
    }
    It 'the wrong tenant stops the run' {
        Get-Reason { Get-Person E1001 (New-DemoContext { $_.domain = 'other.example' }) } | Should -Be 'WrongTenant: '
    }
}

Describe 'The limit: 3 people and 10%' {
    It '<Leaving> of <Open> open accounts: <Result>' -ForEach @(
        @{ Leaving = 3; Open = 30; Result = 'no error' }, @{ Leaving = 4; Open = 100; Result = 'TooManyDepartures' }
        @{ Leaving = 3; Open = 29; Result = 'TooManyDepartures' }, @{ Leaving = 2; Open = 20; Result = 'no error' }
        @{ Leaving = 2; Open = 19; Result = 'TooManyDepartures' }, @{ Leaving = 1; Open = 9; Result = 'TooManyDepartures' }
        @{ Leaving = 0; Open = 0; Result = 'no error' }
    ) {
        $people = @(foreach ($i in 1..30) { [pscustomobject]@{ Number = "E$i"; StillOpen = $i -le $Leaving } })
        Get-Reason { Assert-SafetyLimit -Plan ([pscustomobject]@{ People = $people; Open = $Open }) } | Should -Match "^$Result"
    }
    It 'counts an administrator who left, and not a departure that has already started' {
        $plan = Get-LifecyclePlan -Context (New-DemoContext { (Get-DemoUser $_ 'E1007').open = $false }) -Employees (Get-DemoEmployee)
        @($plan.People | Where-Object StillOpen).Number | Should -Be 'E1020'
        ($plan.People | Where-Object Number -EQ 'E1007').Kind | Should -Be 'Departure'
    }
}
