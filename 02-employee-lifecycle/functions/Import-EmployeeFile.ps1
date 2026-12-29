function Import-EmployeeFile {
    <#
    .SYNOPSIS
        Reads the HR file. One mistake refuses the whole file, before any change.
        The error gives the line and the column, never the value.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [string] $Path,
        [Parameter(Mandatory)] [AllowNull()] [AllowEmptyCollection()] [string[]] $Departments
    )

    if (-not (Test-Path -LiteralPath $Path)) { Stop-Lifecycle -Reason EmptyFile }
    $text = [string](Get-Content -LiteralPath $Path -Raw -Encoding utf8)
    # A file saved in another encoding would create people with broken accents.
    if ($text.Contains([char]0xFFFD)) { Stop-Lifecycle -Reason EmployeeFile -Detail 'UTF-8' }
    $rows = @($text | ConvertFrom-Csv)
    if (-not $rows) { Stop-Lifecycle -Reason EmptyFile }

    $columns = 'EmployeeId', 'FirstName', 'LastName', 'Department', 'ManagerId', 'StartDate', 'EndDate'
    $missing = @($columns | Where-Object { $_ -notin $rows[0].PSObject.Properties.Name })
    if ($missing) { Stop-Lifecycle -Reason EmployeeFile -Detail ($missing -join ', ') }

    $wrong = [System.Collections.Generic.List[string]]::new()
    $seen = @{}
    $line = 1
    $people = foreach ($row in $rows) {
        $line++
        $value = @{}
        foreach ($column in $columns) { $value[$column] = ([string]$row.$column).Trim() }

        # 15 digits at most: Entra ID accepts 16 characters.
        if ($value.EmployeeId -cnotmatch '^E\d{4,15}$' -or $seen[$value.EmployeeId]) { $wrong.Add("L$line EmployeeId") }
        $seen[$value.EmployeeId] = $true
        foreach ($column in 'FirstName', 'LastName') { if (-not $value[$column]) { $wrong.Add("L$line $column") } }
        # An unknown department must never mean "no groups".
        if ($value.Department -notin $Departments) { $wrong.Add("L$line Department") }
        if ($value.ManagerId -and $value.ManagerId -cnotmatch '^E\d{4,15}$') { $wrong.Add("L$line ManagerId") }

        $day = @{ StartDate = $null; EndDate = $null }
        foreach ($column in 'StartDate', 'EndDate') {
            if (-not $value[$column] -and $column -eq 'EndDate') { continue }
            $date = [System.DateOnly]::MinValue
            if ([System.DateOnly]::TryParseExact($value[$column], 'yyyy-MM-dd', [cultureinfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::None, [ref]$date)) { $day[$column] = $date }
            else { $wrong.Add("L$line $column") }
        }
        if ($day.StartDate -and $day.EndDate -and $day.EndDate -lt $day.StartDate) { $wrong.Add("L$line EndDate") }

        [pscustomobject]@{
            Number     = $value.EmployeeId
            FirstName  = $value.FirstName
            LastName   = $value.LastName
            Name       = "$($value.FirstName) $($value.LastName)"
            Department = $value.Department
            Manager    = $value.ManagerId
            FirstDay   = $day.StartDate
            LastDay    = $day.EndDate
        }
    }
    if ($wrong.Count) { Stop-Lifecycle -Reason EmployeeFile -Detail (($wrong | Select-Object -First 20) -join ', ') }
    $people
}
