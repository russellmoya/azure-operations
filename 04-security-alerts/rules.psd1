# The rules of the score. The README shows the same tables, and a test compares them.
@{
    # Points for the most severe alert of the incident. An unknown severity counts as medium.
    Severity   = @{ High = 60; Medium = 30; Low = 15; Informational = 5; Unknown = 30 }

    # Rules that raise the score
    Raise      = @(
        @{ Name = 'Sensitive'; Points = 30 }
        @{ Name = 'UnusualCountry'; Points = 20 }
        @{ Name = 'RecentChange'; Points = 15 }
        @{ Name = 'PastReal'; Points = 15 }
        @{ Name = 'NewDevice'; Points = 10 }
        @{ Name = 'SeveralProducts'; Points = 10; Minimum = 2 }
        @{ Name = 'SeveralAlerts'; Points = 10; Minimum = 3 }
        @{ Name = 'SeveralUsers'; Points = 10; Minimum = 3 }
    )

    # The only rule that lowers the score. It never applies if a rule above applies, or if a fact is not verified.
    Lower      = @{ Name = 'PastHarmless'; Points = -25 }

    # Lowest score of each level. Below "Attention", the incident is "Information".
    Levels     = @{ Critical = 60; Attention = 30 }

    Limits     = @{
        UsualDays    = 3   # a country is usual after sign-ins on this number of different days
        UsualGapDays = 7   # sign-ins this close to the first alert prove nothing
        ChangeDays   = 7   # changes are read from this number of days before the first alert
        HarmlessDays = 3   # similar alerts closed as harmless, on this number of different days
    }

    # Changes that matter, by the names that Entra gives them
    Changes    = @(
        @{ Kind = 'SignInMethod'; Like = '*security info*' }
        @{ Kind = 'Password'; Like = '*reset*password*' }
        @{ Kind = 'Password'; Like = '*change*password*' }
        @{ Kind = 'Role'; Like = 'Add*member to role*' }
        @{ Kind = 'Consent'; Like = 'Consent to application*' }
        @{ Kind = 'Consent'; Like = 'Add delegated permission grant*' }
    )

    # Kind of an incident: by product if Always is $true, then by category, then by product. Never by title.
    Categories = @{
        PrivilegeEscalation = 'Admin'
        Persistence         = 'Admin'
        Exfiltration        = 'Data'
        Collection          = 'Data'
        Ransomware          = 'Device'
        Malware             = 'Device'
        CredentialAccess    = 'Account'
        InitialAccess       = 'Account'
    }
    Products   = @{
        microsoftDefenderForEndpoint  = @{ Name = 'Microsoft Defender for Endpoint'; Kind = 'Device'; Always = $true }
        microsoftDefenderForOffice365 = @{ Name = 'Microsoft Defender for Office 365'; Kind = 'Mail'; Always = $true }
        dataLossPrevention            = @{ Name = 'Microsoft Data Loss Prevention'; Kind = 'Data'; Always = $true }
        microsoftDefenderForCloud     = @{ Name = 'Microsoft Defender for Cloud'; Kind = 'Cloud'; Always = $true }
        azureAdIdentityProtection     = @{ Name = 'Microsoft Entra ID Protection'; Kind = 'Account'; Always = $false }
        microsoftDefenderForIdentity  = @{ Name = 'Microsoft Defender for Identity'; Kind = 'Account'; Always = $false }
        microsoftDefenderForCloudApps = @{ Name = 'Microsoft Defender for Cloud Apps'; Kind = 'Account'; Always = $false }
        microsoftAppGovernance        = @{ Name = 'App Governance'; Kind = 'Cloud'; Always = $false }
        microsoft365Defender          = @{ Name = 'Microsoft Defender XDR'; Kind = 'Other'; Always = $false }
        microsoftSentinel             = @{ Name = 'Microsoft Sentinel'; Kind = 'Other'; Always = $false }
    }

    # Words of a title that may be shown and sent to an AI. Every other word is hidden, because it could be
    # a name. Add your own words here if a title is hard to read. Never add the name of a person.
    KnownWords = '
        a about above access accessed account accounts across action active activities activity actor added adding addition
        additional addresses address admin administrator administrators after agent alert alerts all allowed an and anomalous
        anonymous another antivirus any api app application applications apps as at atypical attack attacks attempt attempted
        attempts authentication authenticator azure backdoor backup backups bad based be been before behavior behaviour
        blocked browser brute bulk by bypass campaign can certificate change changed changes channel cleared click clicked
        close closed cloud code collection command commands common communication compromise compromised conditional connection
        connections consent container contain containing contains control copied copy country create created creation
        credential credentials critical data database dangerous default defender delegated delete deleted deletion delivered
        delivery deployment detected detection device devices different directory disabled discovery dlp dns document
        documents domain domains download downloaded downloads driver due dump dumping during elevated elevation email emails
        enabled encryption endpoint entra error escalation event events evidence excessive exchange executable executed
        execution exfiltration exploit exposed external failed failure failures familiar file files firewall first followed
        for force forwarding found from function global grant granted group groups guest hack hacktool has high host identity
        ignore impossible in inbound inbox increase indicator infected information infrequent initial injection instructions
        inside interactive internal internet into invalid is it its key keys known large lateral leaked legacy linked linux
        list local location locations lockout locked log logon logons logs low lsass machine mail mailbox malicious malware
        management manipulation many mapping mass matched medium member memory message messages method methods mfa microsoft
        mining modified monitoring movement multi multifactor multiple name network new no not number oauth object observed
        of office on onedrive one only operation or organization other out outbound outside over owner parent partner
        password passwords path pattern permission permissions persistence phish phishing physical point policy port portal
        possible potential potentially powershell prevented prevention privilege privileged privileges process product
        properties protection protocol public quarantined query ransomware rare reconnaissance recent registered
        registration registry remote removed report reported request requests reset resource resources result results risk
        risky role roles rule rules run running scan scanner scanning scheduled script secret secrets security sensitive
        sent sentinel server servers service services session several severity shadow share shared sharepoint sharing sign
        signed signin signs smb software source spam spoofing spray spraying sql start started stolen storage stored
        success successful suspected suspicious system tampering target task teams tenant test testing than that the theft
        then this threat through time to token tokens tool tools tor traffic transfer travel trojan tunnel unauthorized
        uncommon unexpected unfamiliar unknown unusual unwanted update updated upload uploaded url urls usage use used user
        users using value vault verification version via virtual virus volume vpn vulnerability vulnerable was web were when
        windows single stage involving window with within without workload write your'
}
