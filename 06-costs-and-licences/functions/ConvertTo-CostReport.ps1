function ConvertTo-CostReport {
    <#
    .SYNOPSIS
        Writes the costs and licences report as Markdown. The first line is the conclusion.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [object[]] $Results,
        [Parameter(Mandatory)] [object] $Comparison
    )

    $items = @($Results | ForEach-Object { $_.Items })
    $problems = @($items | Where-Object { (Get-Field $_ 'Kind') -in $null, 'Problem' } | Sort-Object { $_.Level -ne 'Critical' })
    $advice = @(Get-RankedItem -Items @($items | Where-Object { (Get-Field $_ 'Kind') -eq 'Recommendation' }))
    $questions = @($items | Where-Object { (Get-Field $_ 'Kind') -eq 'Question' })
    $notes = @($items | Where-Object { (Get-Field $_ 'Kind') -eq 'Note' })
    $total = Get-SavingTotal -Context $Context -Items $advice
    # An item with a decision is in the follow-up. It is not "no longer found".
    $gone = @($Comparison.Solved | Where-Object { $_.id -notin $items.Id -and -not (Get-Decision -Context $Context -Id $_.id) })

    $headline = if (-not $problems -and -not $advice -and -not $questions) { Get-Text -Context $Context -Key 'Headline.Fine' }
    elseif ($total) { Get-Text -Context $Context -Key 'Headline.Saving' -Values $problems.Count, $advice.Count, $questions.Count, $total }
    else { Get-Text -Context $Context -Key 'Headline.Found' -Values $problems.Count, $advice.Count, $questions.Count }

    $lines = @(
        "**$headline**"
        ''
        if ($Context.IsDemo) { Get-Text -Context $Context -Key 'Report.Demo'; '' }
        $off = @($Results | Where-Object Status -EQ 'Off' | ForEach-Object { Get-Text -Context $Context -Key "Check.$($_.Name)" })
        if ($off) { Get-Text -Context $Context -Key 'Report.Off' -Values ($off -join ', '); '' }

        Get-Text -Context $Context -Key 'Report.Date' -Values (Format-ReportDate -Context $Context -Date $Context.Now), $Context.Settings.TimeZone
        if ($Context.PreviousState) {
            $date = Format-ReportDate -Context $Context -Date (ConvertTo-UtcDate $Context.PreviousState.date)
            Get-Text -Context $Context -Key 'Report.Compared' -Values $date, @($items | Where-Object Change -EQ 'New').Count, @($items | Where-Object Change -EQ 'Open').Count, $gone.Count
        }
        else { Get-Text -Context $Context -Key 'Report.NoPrevious' }
        ''

        if ($Results | Where-Object { $_.Name -eq 'AzureCosts' -and $_.Status -eq 'Done' }) { Get-CostSection -Context $Context }

        if ($problems) {
            "## $(Get-Text -Context $Context -Key 'Report.Problems') ($($problems.Count))"
            ''
            foreach ($item in $problems) {
                "### $($item.What)"
                ''
                $level = Get-Text -Context $Context -Key "Level.$($item.Level)"
                $since = Get-Text -Context $Context -Key 'Report.FirstSeen' -Values (Format-ReportDate -Context $Context -Date $item.FirstSeen -DayOnly)
                "- $(Get-Text -Context $Context -Key 'Field.Level') $level, $since"
                "- $(Get-Text -Context $Context -Key 'Field.Impact') $($item.Impact)"
                "- $(Get-Text -Context $Context -Key 'Field.Action') $($item.Action)"
                if ($item.Link) { "- [$(Get-Text -Context $Context -Key 'Field.Link')]($($item.Link))" }
                ''
            }
        }

        if ($advice) {
            "## $(Get-Text -Context $Context -Key 'Report.Advice') ($($advice.Count))"
            ''
            Get-Text -Context $Context -Key 'Advice.Order'
            ''
            Get-Text -Context $Context -Key 'Advice.Header'
            '|---:|---|---|---|---|'
            $number = 0
            foreach ($item in $advice) {
                $number++
                "| $number | $($item.What) | $($item.SavingText) | $(Get-Text -Context $Context -Key "Size.$($item.Risk)") | $(Get-Text -Context $Context -Key "Size.$($item.Effort)") |"
            }
            ''
        }
        $number = 0
        foreach ($item in $advice + $questions) {
            $number++
            if ($questions -and $item -eq $questions[0]) {
                $number = 1
                "## $(Get-Text -Context $Context -Key 'Report.Questions') ($($questions.Count))"
                ''
                Get-Text -Context $Context -Key 'Questions.Intro'
                ''
            }
            "### $number. $($item.What)"
            ''
            "- $(Get-Text -Context $Context -Key "Field.$($item.Kind)") $($item.SavingText)"
            "- $(Get-Text -Context $Context -Key 'Field.Risk') $(Get-Text -Context $Context -Key "Size.$($item.Risk)"). $($item.Impact)"
            "- $(Get-Text -Context $Context -Key 'Field.Effort') $(Get-Text -Context $Context -Key "Size.$($item.Effort)")"
            "- $(Get-Text -Context $Context -Key 'Field.Proof') $($item.Proof)"
            $decision = Get-Decision -Context $Context -Id $item.Id
            $state = if (-not $decision) { Get-Text -Context $Context -Key 'State.Proposed' }
            elseif ($decision.State -eq 'Accepted') { Get-Text -Context $Context -Key 'FollowUp.Accepted' -Values (Format-Day $decision.Date) }
            elseif ($decision.State -eq 'Done') { Get-Text -Context $Context -Key 'State.StillFound' -Values (Format-Day $decision.Date) }
            else { Get-Text -Context $Context -Key 'State.Again' -Values (Format-Day $decision.Date) }
            $since = Get-Text -Context $Context -Key 'Report.FirstSeen' -Values (Format-ReportDate -Context $Context -Date $item.FirstSeen -DayOnly)
            "- $(Get-Text -Context $Context -Key 'Field.State') $state, $since"
            "- $(Get-Text -Context $Context -Key 'Field.Hand') $($item.Action)"
            $step = 0
            foreach ($text in $item.Steps) { $step++; "  $step. $text" }
            if ($item.Link) { "- [$(Get-Text -Context $Context -Key 'Field.Link')]($($item.Link))" }
            ''
        }

        Get-FollowUpSection -Context $Context -Items $items

        if ($notes) {
            "## $(Get-Text -Context $Context -Key 'Report.Notes')"
            ''
            foreach ($note in $notes) { "- $($note.What)" }
            ''
        }
        foreach ($list in @{ Key = 'Gone'; Items = $gone }, @{ Key = 'Unknown'; Items = @($Comparison.Unknown) }) {
            if (-not $list.Items) { continue }
            "## $(Get-Text -Context $Context -Key "Report.$($list.Key)") ($($list.Items.Count))"
            ''
            foreach ($item in $list.Items) { "- $($item.what)" }
            ''
        }

        "## $(Get-Text -Context $Context -Key 'Report.Checks')"
        ''
        Get-Text -Context $Context -Key 'Report.TableHeader'
        '|---|---|'
        foreach ($result in $Results) {
            $count = @($result.Items | Where-Object { (Get-Field $_ 'Kind') -notin 'Note', 'NoAction' }).Count
            $text = switch ($result.Status) {
                'Off' { Get-Text -Context $Context -Key 'Result.Off' }
                'Failed' { Get-Text -Context $Context -Key 'Result.Failed' }
                default { if ($count) { Get-Text -Context $Context -Key 'Result.Items' -Values $count } else { Get-Text -Context $Context -Key 'Result.Fine' } }
            }
            "| $(Get-Text -Context $Context -Key "Check.$($result.Name)") | $text |"
        }
    )
    ($lines -join "`n") + "`n"
}
