function Import-FollowUp {
    <#
    .SYNOPSIS
        Reads the decisions of follow-up.psd1 and refuses them, with a clear list, if something is wrong.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)] [string] $Path)

    $errors = [System.Collections.Generic.List[string]]::new()
    $kinds = 'plan-empty|plan-size|disk|address|tags|licence-unassigned|licence-blocked|licence-duplicate|licence-inactive|cost-increase'
    $lines = foreach ($line in (Import-PowerShellDataFile -LiteralPath $Path).Decisions) {
        $id = [string]$line['Id']
        $state = [string]$line['State']
        $dates = foreach ($key in 'Date', 'ReviewAfter') {
            $date = [datetime]::MinValue
            $isValid = [datetime]::TryParseExact([string]$line[$key], 'yyyy-MM-dd', [cultureinfo]::InvariantCulture, 'None', [ref]$date)
            if (-not $isValid -and ($key -eq 'Date' -or $state -eq 'NoAction')) { $errors.Add("$id needs a $key, such as '2027-01-05'.") }
            $date
        }
        if ($id -notmatch "^($kinds):[\w:./() -]+$") { $errors.Add("The Id '$($id -replace '@.*', '(hidden)')' is not known. Copy the line from the report.") }
        if ($state -notin 'Accepted', 'Done', 'Confirmed', 'NoAction') { $errors.Add("$id needs a State: Accepted, Done, Confirmed or NoAction.") }
        foreach ($key in 'Quantity', 'Fewer', 'Before', 'Saving', 'Real') {
            if ($null -ne $line[$key] -and $line[$key] -isnot [int] -and $line[$key] -isnot [double]) { $errors.Add("$key of $id must be a number.") }
        }
        if ($state -eq 'Confirmed' -and $null -eq $line['Real']) { $errors.Add("$id is confirmed: Real is missing.") }

        [pscustomobject]@{
            Id          = $id.ToLowerInvariant()
            State       = $state
            Date        = $dates[0]
            ReviewAfter = $dates[1]
            Quantity    = $line['Quantity'] ?? 1
            Fewer       = $line['Fewer'] ?? 0
            Before      = $line['Before']
            Saving      = $line['Saving']
            Real        = $line['Real']
        }
    }
    foreach ($double in $lines | Where-Object State -NE 'Confirmed' | Group-Object Id | Where-Object Count -GT 1) {
        $errors.Add("$($double.Name) has two open lines. Keep one. Only confirmed lines can repeat.")
    }
    if ($errors.Count) { throw "The follow-up is not valid:`n- $($errors -join "`n- ")" }
    $lines
}
