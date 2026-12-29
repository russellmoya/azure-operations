# Dot-sourced by the tests. Everything comes from the demo folder: a person may change settings.psd1 and employees.csv.
$demo = (Resolve-Path "$PSScriptRoot/../../demo").ProviderPath
$departments = 'Sales', 'Finance', 'Support', 'IT'

function New-DemoContext {
    <# The invented tenant, ready for a test. Change can modify it first. #>
    param([scriptblock] $Change, [string] $Language = 'en')

    $tenant = Get-Content "$demo/tenant.json" -Raw | ConvertFrom-Json
    if ($Change) { $tenant | ForEach-Object $Change }
    $options = @{
        Settings      = Import-LifecycleSetting -Path "$demo/settings.psd1"
        Text          = Import-PowerShellDataFile "$demo/../text/$Language.psd1"
        EmployeesPath = "$demo/employees.csv"
        Tenant        = $tenant
    }
    New-LifecycleContext @options
}

function Get-DemoEmployee {
    <# The rows of the demo. Change receives a table by number, to modify a row. #>
    param([scriptblock] $Change)

    $rows = @(Import-EmployeeFile -Path "$demo/employees.csv" -Departments $departments)
    if ($Change) {
        $byNumber = @{}
        foreach ($row in $rows) { $byNumber[$row.Number] = $row }
        & $Change $byNumber
    }
    $rows
}

function Get-DemoUser($Tenant, $Number) { $Tenant.users | Where-Object number -EQ $Number }

function Invoke-TestRun {
    <# Plans, approves everything (or only Approved) and applies. Returns the plan. #>
    param($Context, $Employees = (Get-DemoEmployee), [string] $Urgent, [scriptblock] $BeforeApply)

    $plan = Get-LifecyclePlan -Context $Context -Employees $Employees -Urgent $Urgent
    $keys = @($plan.People | ForEach-Object { $_.Steps } | Where-Object { $_ -and $_.IsChange } | ForEach-Object Key)
    if ($BeforeApply) {
        # Something changes in the tenant between the approval and the real run.
        $Context.Tenant | ForEach-Object $BeforeApply
        & (Get-Module Lifecycle) { Update-DemoReply -Context $args[0] } $Context
        $plan = Get-LifecyclePlan -Context $Context -Employees $Employees -Urgent $Urgent
    }
    $Context.CanChange = $true
    $Context.Sent.Clear()
    Invoke-LifecyclePlan -Context $Context -Plan $plan -Approved $keys
    $plan
}
