function ConvertTo-PlanReport {
    <#
    .SYNOPSIS
        Writes the plan, or what was done, as Markdown. People appear with their number only.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [string] $Headline,
        [AllowNull()] [object] $Plan,
        [string] $Stop
    )

    $lines = [System.Collections.Generic.List[string]]::new()
    $lines.Add("**$Headline**")
    $lines.Add('')
    $lines.Add((Get-Text -Context $Context -Key 'Report.Date' -Values (Format-ReportDate -Context $Context -Date $Context.Now), $Context.Settings.TimeZone))
    if ($Stop) {
        $lines.Add('')
        $lines.Add($Stop)
        return ($lines -join "`n") + "`n"
    }
    if ($Context.EligibleUnknown) {
        $lines.Add('')
        $lines.Add((Get-Text -Context $Context -Key 'Report.EligibleUnknown'))
    }

    foreach ($kind in 'Departure', 'RoleChange', 'Arrival') {
        $people = @($Plan.People | Where-Object Kind -EQ $kind)
        if (-not $people) { continue }
        $lines.Add('')
        $lines.Add("## $(Get-Text -Context $Context -Key "Kind.$kind") ($($people.Count))")
        foreach ($person in $people) {
            $lines.Add('')
            $lines.Add("### $($person.Number)$(if ($person.Employee.Department) { ", $($person.Employee.Department)" })")
            $lines.Add('')
            $index = 0
            foreach ($step in $person.Steps) {
                $index++
                $text = Get-Text -Context $Context -Key "Step.$($step.Name)" -Values @($step.Values | ForEach-Object { ConvertTo-SafeText $_ })
                if ($step.State -notin 'Planned', 'Listed') { $text = Get-Text -Context $Context -Key 'Step.WithState' -Values $text, (Get-Text -Context $Context -Key "State.$($step.State)") }
                if ($step.Problem) { $text += ". $($step.Problem)" }
                $lines.Add("$index. $text")
            }
            foreach ($group in @(Get-Field $person 'Access.Groups' | Where-Object { $_ -and $_.Kind -ne 'Direct' -and $kind -eq 'Departure' })) {
                $lines.Add("- $(Get-Text -Context $Context -Key "Group.$($group.Kind)" -Values (ConvertTo-SafeText $group.Name))")
            }
        }
    }

    $refused = @($Plan.People | Where-Object Kind -EQ 'Refused')
    $gone = @($Plan.People | Where-Object Kind -EQ 'Gone' | ForEach-Object Number)
    $later = @($Plan.People | Where-Object Kind -EQ 'Later' | ForEach-Object Number)
    if ($refused) {
        $lines.Add('')
        $lines.Add("## $(Get-Text -Context $Context -Key 'Kind.Refused') ($($refused.Count))")
        $lines.Add('')
        foreach ($person in $refused) {
            $key = "Refused.$($person.Reason)"
            $text = "$(Get-Text -Context $Context -Key "$key.What" -Values $person.Number). $(Get-Text -Context $Context -Key "$key.Action")"
            if ($person.StillOpen) { $text += " **$(Get-Text -Context $Context -Key 'Refused.StillOpen')**" }
            $lines.Add("- $text")
        }
    }
    $others = [ordered]@{ 'Other.Later' = $later; 'Other.Gone' = $gone; 'Other.NoRow' = @($Plan.NoRow) }
    if (@($others.Values | ForEach-Object { $_ })) {
        $lines.Add('')
        $lines.Add("## $(Get-Text -Context $Context -Key 'Kind.Other')")
        $lines.Add('')
        foreach ($key in $others.Keys) { if ($others[$key]) { $lines.Add("- $(Get-Text -Context $Context -Key $key -Values ($others[$key] -join ', '))") } }
    }
    ($lines -join "`n") + "`n"
}
