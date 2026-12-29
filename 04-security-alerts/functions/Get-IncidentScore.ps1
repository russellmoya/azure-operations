function Get-IncidentScore {
    <#
    .SYNOPSIS
        Gives the score, the level and the kind of an incident, with every rule that was used.
    .DESCRIPTION
        Uses only fixed values: severity, product, category, counts and verified facts.
        Never a title or another text written outside.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [object] $Incident
    )

    $rules = $Context.Settings.Rules
    $facts = $Incident.Facts
    $first = $Incident.Alerts[0]
    # A copy of a Defender incident in Sentinel is not a second opinion.
    $originals = @($Incident.Alerts | Where-Object { -not $_.IsCopy })

    $counts = @{
        SeveralProducts = @($originals | ForEach-Object Product | Sort-Object -Unique).Count
        SeveralAlerts   = @($originals | ForEach-Object { "$($_.Product)|$($_.Detector)|$($_.Title)" } | Sort-Object -Unique).Count
        SeveralUsers    = $Incident.Users.Count
    }
    $applies = @{
        Sensitive      = $facts.Sensitive -eq 'Yes'
        UnusualCountry = $facts.Country -eq 'Unusual'
        RecentChange   = $facts.Change -eq 'Recent'
        PastReal       = $facts.Past -eq 'Real'
        NewDevice      = $facts.Device -eq 'New'
    }

    $reasons = @([pscustomobject]@{ Rule = "Severity.$($first.Severity)"; Points = $rules.Severity[$first.Severity] })
    $raised = @(
        foreach ($rule in $rules.Raise) {
            $isTrue = if ($rule.ContainsKey('Minimum')) { $counts[$rule.Name] -ge $rule.Minimum } else { $applies[$rule.Name] }
            if ($isTrue) { [pscustomobject]@{ Rule = $rule.Name; Points = $rule.Points } }
        }
    )
    $notVerified = 'NotVerified' -in $facts.Sensitive, $facts.Country, $facts.Device, $facts.Change -or 'Unknown' -in $Incident.Alerts.Severity
    $lowered = @(
        if ($facts.Past -eq 'Harmless' -and -not $raised -and -not $notVerified) {
            [pscustomobject]@{ Rule = $rules.Lower.Name; Points = $rules.Lower.Points }
        }
    )
    $reasons = @($reasons) + $raised + $lowered

    $score = 0
    foreach ($reason in $reasons) { $score += $reason.Points }

    $product = $rules.Products[$first.Product]
    $category = @($first.Categories | Where-Object { $rules.Categories.ContainsKey($_) })
    $kind = if ($product -and $product.Always) { $product.Kind }
    elseif ($category) { $rules.Categories[$category[0]] }
    elseif ($product) { $product.Kind }
    else { 'Other' }

    [pscustomobject]@{
        Score   = $score
        Level   = if ($score -ge $rules.Levels.Critical) { 'Critical' } elseif ($score -ge $rules.Levels.Attention) { 'Attention' } else { 'Information' }
        Kind    = $kind
        Reasons = $reasons
    }
}
