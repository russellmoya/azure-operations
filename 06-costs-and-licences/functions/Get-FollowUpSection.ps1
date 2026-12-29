function Get-FollowUpSection {
    <#
    .SYNOPSIS
        Writes the follow-up: each decision, what was measured, and the lines ready to copy.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [object[]] $Items = @()
    )

    $decisions = @($Context.Resources['/decisions'] | Where-Object { $_ })
    $copy = [System.Collections.Generic.List[string]]::new()
    $today = Format-Day $Context.Now
    $later = Format-Day $Context.Now.AddDays(180)
    $confirmed = @{}

    $table = foreach ($line in $decisions) {
        $currency = if ($line.Id -like 'licence-*') { $Context.Settings.Microsoft365.Currency } else { $Context.Settings.Azure.Currency }
        $isFound = $line.Id -in $Items.Id
        $measured = '-'
        $state = Get-Text -Context $Context -Key "FollowUp.$($line.State)" -Values (Format-Day $line.Date)
        switch ($line.State) {
            'NoAction' { $state = Get-Text -Context $Context -Key 'FollowUp.NoAction' -Values (Format-Day $line.ReviewAfter) }
            'Accepted' { if (-not $isFound) { $state = Get-Text -Context $Context -Key 'FollowUp.AcceptedGone' -Values (Format-Day $line.Date) } }
            'Confirmed' {
                $measured = Format-Money -Context $Context -Amount $line.Real -Currency $currency
                $confirmed[$currency] += [double]$line.Real
            }
            'Done' {
                $answer = Get-MeasuredSaving -Context $Context -Decision $line
                $measured = $answer.Text
                if ($null -ne $answer.Amount) { $copy.Add((ConvertTo-DecisionLine ([ordered]@{ Id = $line.Id; State = 'Confirmed'; Date = $today; Real = [double]$answer.Amount }))) }
            }
        }
        $expected = if ($line.Saving) { Format-Money -Context $Context -Amount $line.Saving -Currency $currency } else { '-' }
        "| $(Protect-Text $line.Id) | $state | $expected | $measured |"
    }

    foreach ($item in $Items) {
        if (Get-Decision -Context $Context -Id $item.Id) { continue }
        if (Get-Field $item 'Usual') { $copy.Add((ConvertTo-DecisionLine ([ordered]@{ Id = $item.Id; State = 'NoAction'; Date = $today; Quantity = [double]$item.Now; ReviewAfter = $later }))) }
        elseif ((Get-Field $item 'Kind') -eq 'Recommendation') {
            $fields = [ordered]@{ Id = $item.Id; State = 'Accepted'; Date = $today; Quantity = $item.Quantity; Before = $item.Before; Saving = $item.Saving }
            if ($item.Fewer) { $fields.Fewer = $item.Fewer }
            $copy.Add((ConvertTo-DecisionLine $fields))
        }
    }
    if (-not $table -and -not $copy.Count) { return }

    "## $(Get-Text -Context $Context -Key 'FollowUp.Title')"
    ''
    if ($table) {
        Get-Text -Context $Context -Key 'FollowUp.Header'
        '|---|---|---:|---|'
        $table
        ''
    }
    if ($confirmed.Count) {
        $sum = ($confirmed.Keys | Sort-Object | ForEach-Object { Format-Money -Context $Context -Amount $confirmed[$_] -Currency $_ }) -join ' + '
        Get-Text -Context $Context -Key 'FollowUp.Total' -Values $sum
        ''
    }
    if ($copy.Count) {
        Get-Text -Context $Context -Key 'FollowUp.Copy'
        ''
        '```powershell'
        $copy
        '```'
        ''
    }
}
