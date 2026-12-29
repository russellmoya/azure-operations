function New-LifecycleContext {
    <#
    .SYNOPSIS
        The shared context, with what this task adds. Nothing can be changed until CanChange is true.
    .PARAMETER Tenant
        The invented tenant of the demo. When present, nothing is ever sent on the network.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [hashtable] $Settings,
        [Parameter(Mandatory)] [hashtable] $Text,
        [string] $EmployeesPath,
        [AllowNull()] [object] $Tenant
    )

    $options = @{ Settings = $Settings; Text = $Text; Now = Get-Date }
    if ($Tenant) {
        $options.Now = $Tenant.now
        $options.DemoReplies = @()
    }
    $context = New-CheckContext @options
    $extra = @{
        Tenant          = $Tenant
        EmployeesPath   = $EmployeesPath
        CanChange       = $false
        # A plan on a computer may go on without the list of eligible administrators. Then it can never be applied.
        IsLocalPlan     = $false
        EligibleUnknown = $false
        # What was sent, without any body. The tests read it.
        Sent            = [System.Collections.Generic.List[string]]::new()
    }
    $context | Add-Member -NotePropertyMembers $extra
    if ($Tenant) { Update-DemoReply -Context $context }
    $context
}
