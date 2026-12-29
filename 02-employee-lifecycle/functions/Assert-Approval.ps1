function Assert-Approval {
    <#
    .SYNOPSIS
        Stops if the environment of this job has no active approval.
    .DESCRIPTION
        Azure DevOps can create a missing environment by itself, without any approval. So the script asks for the
        checks of the environment. If the answer is refused, nothing is changed.
        This is the second lock. The first one is on the service connection: see the README.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)] [object] $Context)

    $project = "$($env:SYSTEM_COLLECTIONURI.TrimEnd('/'))/$([uri]::EscapeDataString($env:SYSTEM_TEAMPROJECT))"
    $uri = "$project/_apis/pipelines/checks/configurations?resourceType=environment&resourceId=$($env:ENVIRONMENT_ID)&`$expand=settings&api-version=7.1-preview.1"
    $approvals = @(Invoke-ReadOnlyRequest -Context $Context -Service AzureDevOps -Uri $uri -All | Where-Object {
            (Get-Field $_ 'type.id') -eq '8c6f20a7-a545-4486-9777-f762fafe0d4d' -and
            (Get-Field $_ 'resource.type') -eq 'environment' -and [string](Get-Field $_ 'resource.id') -eq $env:ENVIRONMENT_ID -and
            -not (Get-Field $_ 'isDisabled')
        })
    if (-not $approvals) { Stop-Lifecycle -Reason NoApproval }
}
