function Get-ProjectTag {
    <#
    .SYNOPSIS
        Reads the project tag of a resource, a group or a cost line. Returns an empty text if there is none.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] [object] $InputObject,
        [Parameter(Mandatory)] [string] $Name
    )

    # A tag name can hold a dot, so Get-Field cannot read it.
    $tags = Get-Field $InputObject 'tags'
    $tag = if ($tags) { $tags.PSObject.Properties[$Name] }
    if ($tag) { ([string]$tag.Value).Trim() } else { '' }
}
