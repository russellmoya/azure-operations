function New-ReportNote {
    <#
    .SYNOPSIS
        Builds one line of the section "Good to know": a limit or a gap that the reader must know.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [string] $Check,
        [Parameter(Mandatory)] [string] $Text,
        [object[]] $Values = @()
    )

    $note = Get-Text -Context $Context -Key "Note.$Text" -Values $Values
    $item = New-ReportItem -Context $Context -Check $Check -Level Information -Id "note:$Text" -Text 'Note' -Values $note
    Add-ItemField -Item $item -Fields @{ Kind = 'Note' }
}
