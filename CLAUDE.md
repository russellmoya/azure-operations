# Azure and Microsoft 365 automations

One folder per task. PowerShell 7.4 or later, Pester 5 tests.

## Rules

- `01-daily-health` is read-only. Never add a command that creates, changes or
  deletes anything in Azure, Microsoft 365 or Azure DevOps.
- All network calls go through `shared/Private/Invoke-HttpGet.ps1`, which only
  sends GET. Do not add Az, Microsoft.Graph or other cloud modules.
- Functions used by checks live in `shared/`. Checks contain no functions.
- A check that cannot run is critical. Never catch an error and return nothing.
- A check starts with `Assert-Setting` for each setting that it needs.
- No test depends on the values of `01-daily-health/settings.psd1`: a person changes
  them. Tests use `demo/settings.psd1`.
- An empty answer is not good news by itself. First prove that access works.
- No secret in any file. No personal data in reports or logs: copy only the
  fields you need, never whole API answers or raw error messages.
- Every text shown to a person exists in `text/en.psd1` and `text/fr.psd1`.
- Never run an Azure or Microsoft 365 command. Use the demo mode and the tests.

## Commands

    Invoke-Pester ./shared/tests, ./01-daily-health/tests
    ./01-daily-health/Start-DailyHealth.ps1 -Demo Problems

If a demo report changes on purpose, update the expected files with
`./01-daily-health/tests/Update-ExpectedReport.ps1` and read the difference.
