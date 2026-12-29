# Which Microsoft product includes which. The report uses it to find duplicate licences.
#
# Checked with the table "Product names and service plan identifiers for licensing" of Microsoft. In the editions
# E1, E3 and E5, or Basic, Standard and Premium, the larger one has a higher version of the same services.
# A pair that is not here is never reported. Products without Teams have other names: they are not in this list.
@{
    Checked  = '2026-12-29'
    Included = @{
        EXCHANGESTANDARD         = @('EXCHANGEENTERPRISE', 'STANDARDPACK', 'O365_BUSINESS_ESSENTIALS')
        EXCHANGEENTERPRISE       = @('ENTERPRISEPACK')
        STANDARDPACK             = @('ENTERPRISEPACK')
        OFFICESUBSCRIPTION       = @('ENTERPRISEPACK')
        ENTERPRISEPACK           = @('ENTERPRISEPREMIUM', 'SPE_E3')
        ENTERPRISEPREMIUM        = @('SPE_E5')
        SPE_E3                   = @('SPE_E5')
        O365_BUSINESS            = @('O365_BUSINESS_PREMIUM')
        O365_BUSINESS_ESSENTIALS = @('O365_BUSINESS_PREMIUM')
        O365_BUSINESS_PREMIUM    = @('SPB')
        AAD_PREMIUM              = @('AAD_PREMIUM_P2', 'EMS', 'SPB')
        AAD_PREMIUM_P2           = @('EMSPREMIUM')
        INTUNE_A                 = @('EMS', 'SPB')
        EMS                      = @('EMSPREMIUM', 'SPE_E3')
        EMSPREMIUM               = @('SPE_E5')
        ATP_ENTERPRISE           = @('THREAT_INTELLIGENCE', 'SPB')
        THREAT_INTELLIGENCE      = @('ENTERPRISEPREMIUM')
        POWER_BI_PRO             = @('ENTERPRISEPREMIUM')
        MCOMEETADV               = @('ENTERPRISEPREMIUM')
        VISIOONLINE_PLAN1        = @('VISIOCLIENT')
    }
}
