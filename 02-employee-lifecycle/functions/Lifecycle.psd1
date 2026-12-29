# Functions of the employee lifecycle. They stay in this folder until another task needs one.
@{
    RootModule           = 'Lifecycle.psm1'
    ModuleVersion        = '1.0.0'
    GUID                 = '6f0b7d0e-6f52-4a55-9c0e-2f1f4f0a7a02'
    Author               = 'azure-operations'
    Description          = 'Plans and applies arrivals, role changes and departures.'
    PowerShellVersion    = '7.4'
    CompatiblePSEditions = @('Core')
    FunctionsToExport    = @(
        'Assert-Approval'
        'Assert-ApprovalEnvironment'
        'Assert-SafetyLimit'
        'ConvertTo-PlanReport'
        'Get-ComparisonPlan'
        'Get-LifecyclePlan'
        'Get-PlanHeadline'
        'Get-SafetyRule'
        'Get-StopText'
        'Import-ApprovedPlan'
        'Import-EmployeeFile'
        'Import-LifecycleSetting'
        'Invoke-LifecyclePlan'
        'New-LifecycleContext'
    )
    CmdletsToExport      = @()
    VariablesToExport    = @()
    AliasesToExport      = @()
}
