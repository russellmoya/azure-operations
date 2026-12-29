<#
.SYNOPSIS
    6. Azure DevOps pipelines whose last run failed.
#>
[CmdletBinding()]
param([Parameter(Mandatory)] [object] $Context)

$check = 'Pipelines'
$devOps = $Context.Settings.AzureDevOps
$base = "$($devOps.OrganizationUrl.TrimEnd('/'))/$([uri]::EscapeDataString($devOps.Project))"

# Azure DevOps hides what you may not see and answers with an empty list. A project
# that runs this report has at least one pipeline: seeing none means no access.
$first = Invoke-ReadOnlyRequest -Context $Context -Service AzureDevOps -Uri "$base/_apis/build/definitions?`$top=1&api-version=7.1"
if (-not @(Get-Field $first 'value').Count) { Stop-Check -Reason NothingVisible }

$since = (Get-LookBack -Context $Context -Check $check).ToString('yyyy-MM-ddTHH:mm:ssZ', [cultureinfo]::InvariantCulture)
$uri = "$base/_apis/build/builds?statusFilter=completed&queryOrder=finishTimeDescending&minTime=$([uri]::EscapeDataString($since))&`$top=1000&api-version=7.1"

$requests = 0
$runs = foreach ($run in Invoke-ReadOnlyRequest -Context $Context -Service AzureDevOps -Uri $uri -All) {
    $id = Get-Field $run 'definition.id' -Required
    $name = Get-Field $run 'definition.name' -Required
    # A critical item makes this report fail. Without this line, it would report itself tomorrow.
    if ([string]$id -eq $Context.OwnPipelineId -or $name -in $devOps.Ignore) { continue }

    $result = Get-Field $run 'result' -Required
    if ($result -notin 'succeeded', 'partiallySucceeded', 'failed') { continue }
    if ((Get-Field $run 'reason') -eq 'pullRequest') {
        if ($result -eq 'failed') { $requests++ }
        continue
    }
    $branch = [string](Get-Field $run 'sourceBranch')
    [pscustomobject]@{
        Key    = "$id|$branch"
        Id     = $id
        Name   = $name
        Branch = $branch
        Result = $result
        RunId  = Get-Field $run 'id' -Required
        Finish = ConvertTo-UtcDate (Get-Field $run 'finishTime' -Required)
    }
}

# Each branch counts alone: a good run on another branch must not hide a failure.
foreach ($group in $runs | Group-Object Key) {
    $history = @($group.Group | Sort-Object Finish)
    $last = $history[-1]

    # A branch name can hold a person's name. Only the main branch is named.
    $isMain = $last.Branch -in 'refs/heads/main', 'refs/heads/master'
    $suffix = ''
    if (-not $isMain) {
        $hash = [System.Security.Cryptography.SHA256]::HashData([System.Text.Encoding]::UTF8.GetBytes($last.Branch))
        $suffix = ':' + [System.BitConverter]::ToString($hash, 0, 4).Replace('-', '')
    }
    $label = Get-Text -Context $Context -Key $(if ($isMain) { 'Branch.Main' } else { 'Branch.Other' })
    $item = @{
        Id     = "pipeline:$($last.Id)$suffix"
        Values = $last.Name, $label
        Since  = $last.Finish
        Link   = "$base/_build/results?buildId=$($last.RunId)"
    }

    if ($last.Result -eq 'failed') {
        for ($i = $history.Count - 1; $i -ge 0 -and $history[$i].Result -eq 'failed'; $i--) { $item.Since = $history[$i].Finish }
        New-ReportItem -Context $Context -Check $check -Level Attention -Text 'Pipeline.Failed' @item
    }
    elseif ($last.Result -eq 'partiallySucceeded') {
        New-ReportItem -Context $Context -Check $check -Level Information -Text 'Pipeline.Partial' @item
    }
    elseif ($history.Result -contains 'failed') {
        New-ReportItem -Context $Context -Check $check -Level Information -Text 'Pipeline.Recovered' @item
    }
}

if ($requests) {
    New-ReportItem -Context $Context -Check $check -Level Information -Id 'pipeline:pull-requests' -Text 'Pipeline.Requests' -Values $requests -Link "$base/_build"
}
