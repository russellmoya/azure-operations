function Get-ComparisonPlan {
    <#
    .SYNOPSIS
        The plan, made once for the four checks of the weekly comparison. Same code as a real run, so
        "no difference" and "nothing to do" always mean the same thing.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)] [object] $Context)

    if (-not $Context.Resources.ContainsKey('Plan')) {
        $employees = @(Import-EmployeeFile -Path $Context.EmployeesPath -Departments @($Context.Settings.Departments.Keys))
        $plan = Get-LifecyclePlan -Context $Context -Employees $employees
        $Context.Resources['Plan'] = $plan
    }
    $Context.Resources['Plan']
}
