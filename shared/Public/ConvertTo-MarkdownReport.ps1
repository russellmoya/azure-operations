function ConvertTo-MarkdownReport {
    <#
    .SYNOPSIS
        Writes the report as Markdown. The first line is the conclusion.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [object[]] $Results,
        [Parameter(Mandatory)] [object] $Comparison,
        [AllowNull()] [AllowEmptyString()] [string] $Summary
    )

    $items = @($Results | ForEach-Object { $_.Items })
    $count = @($items | Where-Object Level -NE 'Information').Count
    $lines = [System.Collections.Generic.List[string]]::new()

    $headline = switch ($count) {
        0 { Get-Text -Context $Context -Key 'Headline.Fine' }
        1 { Get-Text -Context $Context -Key 'Headline.One' }
        default { Get-Text -Context $Context -Key 'Headline.Many' -Values $count }
    }
    $lines.Add("**$headline**")
    $lines.Add('')

    $off = @($Results | Where-Object Status -EQ 'Off' | ForEach-Object { Get-Text -Context $Context -Key "Check.$($_.Name)" })
    if ($off) {
        $lines.Add((Get-Text -Context $Context -Key 'Report.Off' -Values ($off -join ', ')))
        $lines.Add('')
    }

    $lines.Add((Get-Text -Context $Context -Key 'Report.Date' -Values (Format-ReportDate -Context $Context -Date $Context.Now), $Context.Settings.TimeZone))
    if ($Context.PreviousState) {
        $new = @($items | Where-Object Change -EQ 'New').Count
        $open = @($items | Where-Object Change -EQ 'Open').Count
        $date = Format-ReportDate -Context $Context -Date (ConvertTo-UtcDate $Context.PreviousState.date)
        $lines.Add((Get-Text -Context $Context -Key 'Report.Compared' -Values $date, $new, $open, $Comparison.Solved.Count))
    }
    else {
        $lines.Add((Get-Text -Context $Context -Key 'Report.NoPrevious'))
    }
    $lines.Add('')

    if ($Summary) {
        $lines.Add("## $(Get-Text -Context $Context -Key 'Report.Summary')")
        $lines.Add('')
        $lines.Add($Summary)
        $lines.Add('')
    }

    foreach ($level in 'Critical', 'Attention', 'Information') {
        $group = @($items | Where-Object Level -EQ $level)
        if (-not $group) { continue }
        $lines.Add("## $(Get-Text -Context $Context -Key "Level.$level") ($($group.Count))")
        $lines.Add('')
        foreach ($item in $group) {
            $lines.Add("### $($item.What)")
            $lines.Add('')
            $since = if ($item.Since) { Format-ReportDate -Context $Context -Date $item.Since }
            elseif ($item.FirstSeen) { Get-Text -Context $Context -Key 'Report.FirstSeen' -Values (Format-ReportDate -Context $Context -Date $item.FirstSeen) }
            if ($item.Change) { $lines.Add("- $(Get-Text -Context $Context -Key 'Field.State') $(Get-Text -Context $Context -Key "Change.$($item.Change)")") }
            # Maintenance can be announced for a later date.
            $label = if ($item.Since -and $item.Since -gt $Context.Now) { 'Field.Starts' } else { 'Field.Since' }
            if ($since) { $lines.Add("- $(Get-Text -Context $Context -Key $label) $since") }
            $lines.Add("- $(Get-Text -Context $Context -Key 'Field.Impact') $($item.Impact)")
            $lines.Add("- $(Get-Text -Context $Context -Key 'Field.Action') $($item.Action)")
            if ($item.Link) { $lines.Add("- [$(Get-Text -Context $Context -Key 'Field.Link')]($($item.Link))") }
            $lines.Add('')
        }
    }

    foreach ($list in 'Solved', 'Unknown') {
        $group = @($Comparison.$list)
        if (-not $group) { continue }
        $lines.Add("## $(Get-Text -Context $Context -Key "Report.$list") ($($group.Count))")
        $lines.Add('')
        foreach ($item in $group) { $lines.Add("- $($item.what)") }
        $lines.Add('')
    }

    $lines.Add("## $(Get-Text -Context $Context -Key 'Report.Checks')")
    $lines.Add('')
    $lines.Add((Get-Text -Context $Context -Key 'Report.TableHeader'))
    $lines.Add('|---|---|')
    foreach ($result in $Results) {
        $problems = @($result.Items | Where-Object { $_.Level -ne 'Information' }).Count
        $text = switch ($result.Status) {
            'Off' { Get-Text -Context $Context -Key 'Result.Off' }
            'Failed' { Get-Text -Context $Context -Key 'Result.Failed' }
            default { if ($problems) { Get-Text -Context $Context -Key 'Result.Items' -Values $problems } else { Get-Text -Context $Context -Key 'Result.Fine' } }
        }
        $lines.Add("| $(Get-Text -Context $Context -Key "Check.$($result.Name)") | $text |")
    }
    ($lines -join "`n") + "`n"
}
