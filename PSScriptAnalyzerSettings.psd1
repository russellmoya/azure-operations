@{
    Severity     = @('Error', 'Warning', 'Information')
    ExcludeRules = @(
        # Our New-, Import- and Stop- functions only build objects in memory.
        # Commands that really change something are blocked by the read-only test.
        'PSUseShouldProcessForStateChangingFunctions'
        # The scripts talk to a person or to a pipeline log. Write-Host is right there.
        'PSAvoidUsingWriteHost'
        # Files are UTF-8 without BOM, which PowerShell 7 reads correctly.
        'PSUseBOMForUnicodeEncodedFile'
    )
}
