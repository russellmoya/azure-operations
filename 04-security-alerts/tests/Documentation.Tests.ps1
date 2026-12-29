BeforeAll {
    $readme = Get-Content "$PSScriptRoot/../README.md" -Raw
    $rules = Import-PowerShellDataFile "$PSScriptRoot/../rules.psd1"
    $text = Import-PowerShellDataFile "$PSScriptRoot/../text/en.psd1"
}

Describe 'README' {
    It 'shows the same points as rules.psd1' {
        foreach ($name in $rules.Severity.Keys) { $readme | Should -Match "(?mi)^\| $($text["Rule.Severity.$name"]) \| \+$($rules.Severity[$name]) \|" }
        foreach ($rule in $rules.Raise) { $readme | Should -Match "(?mi)^\| $($text["Rule.$($rule.Name)"]) \| \+$($rule.Points) \|" }
        $readme | Should -Match "(?mi)^\| $($text["Rule.$($rules.Lower.Name)"]) \| $($rules.Lower.Points) \|"
        $readme | Should -Match "Urgent: $($rules.Levels.Critical) or more"
        $readme | Should -Match "To look at: $($rules.Levels.Attention) to $($rules.Levels.Critical - 1)"
    }
    It 'says that urgent alerts must still come directly from Defender or Sentinel, before anything else' {
        $readme.IndexOf('Urgent alerts must still come directly from Defender or Sentinel') | Should -BeIn (1..900)
    }
    It 'gives the permission of each source' {
        foreach ($name in 'Defender', 'Sentinel', 'Roles', 'EligibleRoles', 'SignIns', 'Changes') { $readme | Should -Match "(?m)^\| ``$name`` \|" }
        $readme | Should -Not -Match 'ReadWrite'
    }
    It 'has the parts that a new person needs' {
        foreach ($title in 'How it works', 'Minimum permissions', 'Risks', 'Interview demo, 2 minutes') { $readme | Should -Match "(?m)^## $title" }
    }
}
