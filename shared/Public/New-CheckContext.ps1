function New-CheckContext {
    <#
    .SYNOPSIS
        Groups what every check needs: settings, texts, the time of the run and the previous report.
    .PARAMETER DemoReplies
        Sample answers. When present, nothing is ever sent on the network.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [hashtable] $Settings,
        [Parameter(Mandatory)] [hashtable] $Text,
        [Parameter(Mandatory)] [datetime] $Now,
        [AllowNull()] [object] $PreviousState,
        [AllowNull()] [object[]] $DemoReplies,
        [AllowNull()] [string] $OwnPipelineId
    )

    [pscustomobject]@{
        Settings      = $Settings
        Text          = $Text
        Now           = $Now.ToUniversalTime()
        PreviousState = $PreviousState
        IsDemo        = $null -ne $DemoReplies
        DemoReplies   = $DemoReplies
        DemoCalls     = @{}
        Tokens        = @{}
        Resources     = @{}
        SilentHosts   = [System.Collections.Generic.List[string]]::new()
        OwnPipelineId = $OwnPipelineId
    }
}
