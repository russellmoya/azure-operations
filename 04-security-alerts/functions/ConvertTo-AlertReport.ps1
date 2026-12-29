function ConvertTo-AlertReport {
    <#
    .SYNOPSIS
        Writes the report as Markdown. The first line is the conclusion.
    .PARAMETER Ai
        The result of Import-AiAnswer. It only adds one marked line to an incident.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [object[]] $Incidents,
        [Parameter(Mandatory)] [object[]] $Sources,
        [object[]] $Problems,
        [Parameter(Mandatory)] [hashtable] $Aliases,
        [Parameter(Mandatory)] [hashtable] $Counts,
        [AllowNull()] [object] $Ai
    )

    $lines = [System.Collections.Generic.List[string]]::new()
    $byLevel = @{}
    foreach ($level in 'Critical', 'Attention', 'Information') { $byLevel[$level] = @($Incidents | Where-Object Level -EQ $level) }

    $headline = if ($Incidents) { Get-Text -Context $Context -Key 'Headline.Open' -Values $byLevel.Critical.Count, $byLevel.Attention.Count, $byLevel.Information.Count }
    elseif ($Problems) { Get-Text -Context $Context -Key 'Headline.NoneSeen' }
    else { Get-Text -Context $Context -Key 'Headline.Fine' }
    if ($Problems) { $headline = "$(Get-Text -Context $Context -Key 'Headline.NotComplete') $headline" }
    if ($Context.PreviousState) { $headline = "$headline $(Get-Text -Context $Context -Key 'Headline.New' -Values @($Incidents | Where-Object Change -In 'New', 'More').Count)" }
    $lines.Add("**$headline**")
    $lines.Add('')

    $lines.Add((Get-Text -Context $Context -Key 'Report.Date' -Values (Format-ReportDate -Context $Context -Date $Context.Now), $Context.Settings.TimeZone))
    $lines.Add((Get-Text -Context $Context -Key 'Report.Counts' -Values $Counts.Open, $Incidents.Count))
    $lines.Add((Get-Text -Context $Context -Key 'Report.History' -Values $Counts.Closed, $Context.Settings.Limits.HistoryDays, $Counts.NoVerdict))
    if (-not $Context.PreviousState) { $lines.Add((Get-Text -Context $Context -Key 'Report.NoPrevious')) }
    if ($Counts.UsersLeft) { $lines.Add((Get-Text -Context $Context -Key 'Report.UsersLeft' -Values $Counts.UsersLeft)) }
    $off = @($Sources | Where-Object Status -EQ 'Off' | ForEach-Object { Get-Text -Context $Context -Key "Check.$($_.Name)" })
    if ($off) { $lines.Add((Get-Text -Context $Context -Key 'Report.Off' -Values ($off -join ', '))) }
    if ($Ai) { $lines.Add($Ai.Message) }
    $lines.Add('')
    $lines.Add((Get-Text -Context $Context -Key 'Report.Direct'))
    $lines.Add('')

    if ($Problems) {
        $lines.Add("## $(Get-Text -Context $Context -Key 'Report.Problems') ($($Problems.Count))")
        $lines.Add('')
        foreach ($item in $Problems) {
            $lines.Add("### $($item.What)")
            $lines.Add('')
            $lines.Add("- $(Get-Text -Context $Context -Key 'Field.Impact') $($item.Impact)")
            $lines.Add("- $(Get-Text -Context $Context -Key 'Field.Fix') $($item.Action)")
            if ($item.Link) { $lines.Add("- [$(Get-Text -Context $Context -Key 'Field.Link')]($($item.Link))") }
            $lines.Add('')
        }
    }

    $number = 0
    foreach ($level in 'Critical', 'Attention', 'Information') {
        if (-not $byLevel[$level]) { continue }
        $lines.Add("## $(Get-Text -Context $Context -Key "Level.$level") ($($byLevel[$level].Count))")
        $lines.Add('')
        foreach ($incident in $byLevel[$level]) {
            $number++
            $all = @(@($incident.Users) + @($incident.Devices) + @($incident.Addresses) | ForEach-Object { $Aliases.ByKey[$_] })
            # People for most kinds, devices for the others, and what is known if one is missing
            $people, $machines = @($incident.Users), @($incident.Devices)
            $main = @(if ($incident.Kind -in 'Device', 'Cloud') { if ($machines) { $machines } else { $people } } elseif ($people) { $people } else { $machines })
            $subject = if ($main.Count -gt 1) { Get-Text -Context $Context -Key 'Subject.Many' -Values $Aliases.ByKey[$main[0]], ($main.Count - 1) } elseif ($main) { $Aliases.ByKey[$main[0]] } else { Get-Text -Context $Context -Key 'Subject.None' }
            $inText = if ($main) { $subject } else { Get-Text -Context $Context -Key 'Subject.Unnamed' }
            $facts = $incident.Facts

            $lines.Add("### $number. $(Get-Text -Context $Context -Key "Kind.$($incident.Kind).Title" -Values $subject)")
            $lines.Add('')
            if ($incident.Change) { $lines.Add("- $(Get-Text -Context $Context -Key 'Field.State') $(Get-Text -Context $Context -Key "Change.$($incident.Change)")") }
            $lines.Add("- $(Get-Text -Context $Context -Key 'Field.Summary') $(Get-Text -Context $Context -Key "Kind.$($incident.Kind).Summary" -Values $inText)")

            $reasons = @($incident.Reasons | ForEach-Object { "$(Get-Text -Context $Context -Key "Rule.$($_.Rule)") ($(if ($_.Points -gt 0) { '+' })$($_.Points))" })
            $lines.Add("- $(Get-Text -Context $Context -Key 'Field.Score' -Values $incident.Score) $($reasons -join ', ')")
            if (@($incident.Reasons | Where-Object Points -LT 0)) { $lines.Add("- $(Get-Text -Context $Context -Key 'Field.Lowered') $(Get-Text -Context $Context -Key 'Report.Lowered' -Values $facts.PastCounts[0])") }

            $lines.Add("- $(Get-Text -Context $Context -Key 'Field.Who') $(if ($all) { $all -join ', ' } else { Get-Text -Context $Context -Key 'Report.NoEntity' })")
            $change = Get-Text -Context $Context -Key "Fact.Change.$($facts.Change)"
            if ($facts.ChangeKinds) { $change = "$change ($(@($facts.ChangeKinds | ForEach-Object { Get-Text -Context $Context -Key "ChangeKind.$_" }) -join ', '))" }
            $factTexts = @(
                Get-Text -Context $Context -Key "Fact.Sensitive.$($facts.Sensitive)"
                Get-Text -Context $Context -Key "Fact.Country.$($facts.Country)"
                Get-Text -Context $Context -Key "Fact.Device.$($facts.Device)"
                $change
                Get-Text -Context $Context -Key "Fact.Past.$($facts.Past)" -Values $facts.PastCounts
            )
            $lines.Add("- $(Get-Text -Context $Context -Key 'Field.Context') $($factTexts -join '; ')")
            if ($incident.IsWide) { $lines.Add("- $(Get-Text -Context $Context -Key 'Field.Note') $(Get-Text -Context $Context -Key 'Report.Wide' -Values $Context.Settings.Limits.MaxLinked)") }

            $lines.Add("- $(Get-Text -Context $Context -Key 'Field.Proof')")
            foreach ($line in Get-AlertLine -Context $Context -Incident $incident -Aliases $Aliases) {
                $when = Format-ReportDate -Context $Context -Date $line.First
                if ($line.Count -gt 1) { $when = Get-Text -Context $Context -Key 'Report.Repeated' -Values $when, (Format-ReportDate -Context $Context -Date $line.Last), $line.Count }
                $place = 0
                $links = @($line.Links | ForEach-Object { $place++; "[$place]($_)" })
                $copy = if ($line.IsCopy) { " $(Get-Text -Context $Context -Key 'Report.Copy')" }
                $lines.Add("  - $when, $(Get-Text -Context $Context -Key "Severity.$($line.Severity)"), $($line.Product): $($line.Title)$copy $($links -join ' ')")
            }

            $lines.Add("- $(Get-Text -Context $Context -Key 'Field.Check') $(Get-Text -Context $Context -Key "Kind.$($incident.Kind).Check")")
            $action = if ($level -eq 'Information') { 'Action.Low' } else { "Kind.$($incident.Kind).Action" }
            $lines.Add("- $(Get-Text -Context $Context -Key 'Field.Action') $(Get-Text -Context $Context -Key $action)")
            $wrong = if ($level -eq 'Information') { 'Action.Low.IfActing' } else { "Kind.$($incident.Kind).IfActing" }
            $lines.Add("- $(Get-Text -Context $Context -Key 'Field.IfActing') $(Get-Text -Context $Context -Key $wrong)")
            $lines.Add("- $(Get-Text -Context $Context -Key 'Field.IfIgnoring') $(Get-Text -Context $Context -Key "Kind.$($incident.Kind).IfIgnoring")")
            if ($Ai -and $Ai.Texts.ContainsKey($number)) { $lines.Add("- $(Get-Text -Context $Context -Key 'Field.Ai') $($Ai.Texts[$number])") }
            $lines.Add('')
        }
    }

    $lines.Add("## $(Get-Text -Context $Context -Key 'Report.Sources')")
    $lines.Add('')
    $lines.Add((Get-Text -Context $Context -Key 'Report.TableHeader'))
    $lines.Add('|---|---|')
    foreach ($source in $Sources) { $lines.Add("| $(Get-Text -Context $Context -Key "Check.$($source.Name)") | $(Get-Text -Context $Context -Key "Result.$($source.Status)") |") }
    ($lines -join "`n") + "`n"
}
