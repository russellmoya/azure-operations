function Get-PlanHeadline {
    <#
    .SYNOPSIS
        The conclusion of the run, in one line, without any employee number. IsBad means that a person must act.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [AllowNull()] [object] $Plan,
        [string] $Stop,
        [switch] $Urgent
    )

    $people = if ($Plan) { @($Plan.People) } else { @() }
    $refused = @($people | Where-Object Kind -EQ 'Refused')
    $steps = @($people | ForEach-Object { $_.Steps } | Where-Object { $_ })
    # In a plan, a list that cannot be read must not prevent the approval of an urgent departure.
    $problems = @($steps | Where-Object { $_.State -in 'Failed', 'NotApproved', 'NotTried' -and ($_.IsChange -or $Context.CanChange) })
    $isOpen = $refused.Count -gt 0 -or @($problems | Where-Object { $_.Name -in 'BlockSignIn', 'RevokeSessions' }).Count -gt 0

    $isBad = $true
    $key = if ($Urgent -and ($Stop -or $isOpen)) { 'Headline.NotBlocked' }
    # Never say "nothing was changed" if something was sent before the error.
    elseif ($Stop) { $Context.Sent.Count ? 'Headline.Broken' : 'Headline.Stopped' }
    elseif ($problems) { 'Headline.Unfinished' }
    elseif ($Context.CanChange -and ($refused | Where-Object StillOpen)) { 'Headline.StillOpen' }
    else {
        $isBad = $false
        if ($Context.EligibleUnknown) { 'Headline.LocalPlan' }
        elseif (-not ($steps | Where-Object IsChange)) { 'Headline.Nothing' } elseif ($Context.CanChange) { 'Headline.Done' } else { 'Headline.Plan' }
    }

    $counts = foreach ($kind in 'Departure', 'RoleChange', 'Arrival') { @($people | Where-Object Kind -EQ $kind).Count }
    [pscustomobject]@{
        Text  = Get-Text -Context $Context -Key $key -Values (@($counts) + $refused.Count + $problems.Count + $Stop)
        IsBad = $isBad
    }
}
