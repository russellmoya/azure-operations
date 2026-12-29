function Assert-ApprovalEnvironment {
    <#
    .SYNOPSIS
        A real change runs only in the pipeline, in the approval environment. Checked before the sign-in.
    #>
    [CmdletBinding()]
    param()

    if ($env:TF_BUILD -ne 'True' -or $env:ENVIRONMENT_NAME -ne (Get-SafetyRule).Environment -or $env:ENVIRONMENT_ID -notmatch '^\d+$') {
        Stop-Lifecycle -Reason NoEnvironment
    }
}
