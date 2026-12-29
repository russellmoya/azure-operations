BeforeDiscovery {
    $root = (Resolve-Path "$PSScriptRoot/../..").ProviderPath
    $pages = Get-ChildItem $root -Recurse -Filter *.md | Where-Object { $_.FullName -notmatch '[\\/](output|demo)[\\/]' } |
        ForEach-Object { @{ Path = $_.FullName; Short = [System.IO.Path]::GetRelativePath($root, $_.FullName).Replace('\', '/') } }
    $checkNames = Get-ChildItem "$PSScriptRoot/../checks/*.ps1" | ForEach-Object BaseName
}

Describe 'Documentation' {
    It '<Short> has no broken link' -ForEach $pages {
        $text = Get-Content $Path -Raw
        foreach ($link in [regex]::Matches($text, '\]\((?!https?:)([^)\s]+)\)')) {
            $file, $title = $link.Groups[1].Value.Split('#')
            if ($file) { Join-Path (Split-Path $Path) $file | Should -Exist }
            elseif ($title) {
                $titles = [regex]::Matches($text, '(?m)^#+ (.+?)\r?$') | ForEach-Object { $_.Groups[1].Value.ToLowerInvariant() -replace '[^\w\- ]', '' -replace ' ', '-' }
                $titles | Should -Contain $title
            }
        }
    }
    It 'gives the levels and the permission of <_>' -ForEach $checkNames {
        $name = (Import-PowerShellDataFile "$PSScriptRoot/../text/en.psd1")["Check.$_"]
        [regex]::Matches((Get-Content "$PSScriptRoot/../README.md" -Raw), "(?m)^\| $name \|").Count | Should -Be 2
    }
}
