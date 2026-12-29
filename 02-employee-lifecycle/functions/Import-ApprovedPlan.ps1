function Import-ApprovedPlan {
    <#
    .SYNOPSIS
        Reads the keys of the approved plan. Refuses a plan of another run, of another task, or too old.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [AllowEmptyString()] [string] $Path,
        [Parameter(Mandatory)] [string] $Task
    )

    if (-not $Path -or -not (Test-Path -LiteralPath $Path)) { Stop-Lifecycle -Reason PlanRefused -Detail 'plan.json' }
    $plan = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json
    $made = ConvertTo-UtcDate (Get-Field $plan 'made' -Required)
    if ([string](Get-Field $plan 'run' -Required) -ne $env:BUILD_BUILDID) { Stop-Lifecycle -Reason PlanRefused -Detail 'run' }
    if ((Get-Field $plan 'task') -ne $Task) { Stop-Lifecycle -Reason PlanRefused -Detail 'task' }
    if ($made -lt $Context.Now.AddHours( - (Get-SafetyRule).PlanHours)) { Stop-Lifecycle -Reason PlanRefused -Detail '24 h' }
    @($plan.keys)
}
